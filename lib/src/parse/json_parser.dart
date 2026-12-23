import 'dart:convert';

import '../issue.dart';
import '../repair.dart';
import 'json_node.dart';

/// Reads one JSON object from a model's reply, a chunk at a time.
///
/// It looks at each character once and remembers only where it is, so where
/// the chunks are split makes no difference. Mistakes with one clear meaning
/// are fixed and listed in [repairs]. At the first one that has no clear
/// meaning it sets [issue] and ignores the rest. It never throws.
///
/// A value is marked complete only when what follows shows that it ended. In
/// `{"size": "6" pan"}` the string seems to end after the 6, but the next
/// letter shows that it did not, so `6` is never reported as complete.
final class JsonParser {
  /// The object, or null until its `{` arrives.
  ObjectNode? get root => _root;
  ObjectNode? _root;

  /// Every change made so far, in the order the parser finished reading them.
  final List<Repair> repairs = [];

  /// Why parsing stopped, or null if nothing is wrong so far.
  Issue? get issue => _issue;
  Issue? _issue;

  /// The next character's position in the whole reply.
  int _offset = 0;

  _State _state = _State.outside;

  /// The objects and lists that are open, outermost first.
  final List<_Open> _open = [];

  /// Reads the next piece of the reply.
  void add(String chunk) {
    for (var i = 0; i < chunk.length; i++) {
      if (_issue != null) return;
      _read(chunk.codeUnitAt(i));
      _offset++;
    }
  }

  /// Says that the reply has ended. An unfinished object becomes an [issue].
  void close() {
    if (_issue != null) return;
    if (_root == null) {
      _fail(r'$', 'the reply has no JSON object', 0);
    } else if (_open.isNotEmpty) {
      _fail(_path(), 'the reply ended before the object was complete', _offset);
    } else {
      if (_tag.isNotEmpty && !_thinking) _addText(_tagStart, _offset);
      _endTicks();
      _endOutsideText();
      if (_thinking) {
        _repair(RepairRule.thinkingTags, _thinkingStart, _offset);
      }
    }
  }

  void _read(int c) {
    switch (_state) {
      case _State.outside:
        _readOutside(c);
      case _State.string:
        _readString(c);
      case _State.escape:
        _readEscape(c);
      case _State.unicode:
        _readUnicode(c);
      case _State.word:
        _readWord(c);
      case _State.bareKey:
        _readBareKey(c);
      case _State.slash:
        _readSlash(c);
      case _State.lineComment:
        if (c == _newLine) _endComment(_offset);
      case _State.blockComment:
        if (c == _slash && _lastInComment == _star) _endComment(_offset + 1);
        _lastInComment = c;
      case _State.key ||
          _State.keyAfterComma ||
          _State.colon ||
          _State.value ||
          _State.item ||
          _State.itemAfterComma ||
          _State.afterValue:
        _readBetween(c);
    }
  }

  // Outside the object: text, code fences and thinking.

  int? _textStart;
  int _textEnd = 0;
  int _lastOutside = 0;
  int _ticks = 0;
  bool _inFenceLabel = false;
  int _fenceStart = 0;
  String _tag = '';
  int _tagStart = 0;
  bool _thinking = false;
  int _thinkingStart = 0;

  static const _openTags = ['<think>', '<thinking>'];
  static const _closeTags = ['</think>', '</thinking>'];
  static const _tags = [..._openTags, ..._closeTags];

  void _readOutside(int c) {
    // A tag may be split across chunks, so collect it a character at a time.
    if (_tag.isNotEmpty || c == _less) {
      if (c == _less) {
        if (_tag.isNotEmpty && !_thinking) _addText(_tagStart, _offset);
        _tag = '<';
        if (!_thinking) _tagStart = _offset;
        _endFenceLabel();
        _endTicks();
        return;
      }
      final tag = _tag + String.fromCharCode(c);
      if (_tags.any((t) => t.startsWith(tag))) {
        _tag = tag;
        if (_openTags.contains(tag) && !_thinking) {
          _endOutsideText();
          _thinking = true;
          _thinkingStart = _tagStart;
          _tag = '';
        } else if (_closeTags.contains(tag)) {
          _endOutsideText();
          _repair(
            RepairRule.thinkingTags,
            _thinking ? _thinkingStart : _tagStart,
            _offset + 1,
          );
          _thinking = false;
          _tag = '';
        }
        return;
      }
      if (!_thinking) _addText(_tagStart, _offset);
      _tag = '';
    }
    if (_thinking) return;

    if (_inFenceLabel) {
      if (_isKeyPart(c) || c == _backtick) return;
      _endFenceLabel();
    }
    if (c == _backtick) {
      if (++_ticks == 3) {
        _ticks = 0;
        _endOutsideText();
        _fenceStart = _offset - 2;
        _inFenceLabel = true;
      }
      return;
    }
    _endTicks();
    if (_isSpace(c)) return;

    if (c != _openBrace) {
      _addText(_offset, _offset + 1);
      _lastOutside = c;
    } else if (_root != null) {
      _fail(r'$', 'the reply has more than one JSON object', _offset);
    } else if (_lastOutside == _openBracket) {
      _fail(r'$', 'expected an object, got a list', _offset);
    } else {
      _endOutsideText();
      _start(_root = ObjectNode());
    }
  }

  void _addText(int start, int end) {
    _textStart ??= start;
    _textEnd = end;
  }

  /// One or two backticks are only text.
  void _endTicks() {
    if (_ticks > 0) _addText(_offset - _ticks, _offset);
    _ticks = 0;
  }

  void _endFenceLabel() {
    if (!_inFenceLabel) return;
    _inFenceLabel = false;
    _repair(RepairRule.codeFence, _fenceStart, _offset);
  }

  /// Reports whatever was collected outside the object so far.
  void _endOutsideText() {
    _endFenceLabel();
    final start = _textStart;
    if (start == null) return;
    _repair(RepairRule.surroundingText, start, _textEnd);
    _textStart = null;
  }

  // Between values: brackets, commas, colons, and the start of what is next.

  void _readBetween(int c) {
    if (_isSpace(c)) {
      if (c == _newLine) _sawNewLine = true;
      _sawGap = true;
      return;
    }
    if (c == _slash || c == _hash) {
      _commentStart = _offset;
      _lastInComment = 0;
      _afterComment = _state;
      _state = c == _hash ? _State.lineComment : _State.slash;
      return;
    }
    switch (_state) {
      case _State.key:
        if (c == _closeBrace) return _end();
        _startKey(c);
      case _State.keyAfterComma:
        if (c == _closeBrace) return _endAfterComma();
        _startKey(c);
      case _State.colon:
        if (c != _colon) {
          return _fail(_path(), 'expected ":" after the key', _offset);
        }
        // Now an unquoted word is certain to be a key, not more of a string.
        _completeLast();
        _state = _State.value;
      case _State.value:
        _startValue(c);
      case _State.item:
        if (c == _closeBracket) return _end();
        _startValue(c);
      case _State.itemAfterComma:
        if (c == _closeBracket) return _endAfterComma();
        _startValue(c);
      default:
        _readAfterValue(c);
    }
  }

  void _readAfterValue(int c) {
    final open = _open.last;
    if (c == _comma) {
      _commaOffset = _offset;
      _state = open.isObject ? _State.keyAfterComma : _State.itemAfterComma;
      return;
    }
    if (c == (open.isObject ? _closeBrace : _closeBracket)) return _end();

    final path = _path();
    if (c == _closeBrace || c == _closeBracket) {
      final wanted = open.isObject ? '}' : ']';
      return _fail(
        _openPath(),
        'expected "$wanted", got "${String.fromCharCode(c)}"',
        _offset,
      );
    }
    if (c == _backtick) {
      return _fail(
        _openPath(),
        'the reply ended before the object was complete',
        _offset,
      );
    }
    final afterString = open.last is StringNode;
    final startsNext =
        _closers.containsKey(c) || c == _openBrace || c == _openBracket;
    if (_sawNewLine || startsNext && (_sawGap || !afterString)) {
      _fail(path, 'missing comma after the value', _valueEnd);
    } else if (afterString) {
      _fail(path, 'unescaped quote inside the string', _valueEnd - 1);
    } else {
      _fail(path, 'unexpected text after the value', _offset);
    }
  }

  int _commaOffset = 0;
  int _valueEnd = 0;
  bool _sawGap = false;
  bool _sawNewLine = false;

  void _endAfterComma() {
    _repair(
      RepairRule.trailingComma,
      _commaOffset,
      _commaOffset + 1,
      _openPath(),
    );
    _end();
  }

  void _startKey(int c) {
    if (_closers.containsKey(c)) {
      _completeLast();
      _keyBuffer.clear();
      _startString(c, _keyBuffer, isKey: true);
    } else if (_isKeyStart(c)) {
      _keyBuffer
        ..clear()
        ..writeCharCode(c);
      _tokenStart = _offset;
      _state = _State.bareKey;
    } else {
      _fail(_openPath(), 'expected a key in quotes', _offset);
    }
  }

  void _startValue(int c) {
    if (c == _openBrace) {
      _completeLast();
      _start(ObjectNode());
    } else if (c == _openBracket) {
      _completeLast();
      _start(ListNode());
    } else if (_closers.containsKey(c)) {
      _completeLast();
      final node = StringNode();
      _attach(node);
      _startString(c, node.buffer, isKey: false);
    } else if (c == _comma ||
        c == _colon ||
        c == _closeBrace ||
        c == _closeBracket ||
        c == _backtick) {
      _fail(_nextPath(), 'expected a value', _offset);
    } else {
      _word
        ..clear()
        ..writeCharCode(c);
      _tokenStart = _offset;
      _state = _State.word;
    }
  }

  /// Opens an object or a list.
  void _start(JsonNode node) {
    if (_open.isNotEmpty) {
      _attach(node);
      // Completed values are added to this same map or list later.
      _open.last.put(node.value);
    }
    _open.add(_Open(node));
    _state = node is ObjectNode ? _State.key : _State.item;
  }

  /// Closes the innermost object or list.
  void _end() {
    _completeLast();
    final closed = _open.removeLast();
    closed.node.complete = true;
    if (_open.isEmpty) {
      _state = _State.outside;
    } else {
      _open.last.last = null;
      _afterValue();
    }
  }

  void _afterValue() {
    _valueEnd = _offset + (_state == _State.word ? 0 : 1);
    _sawGap = false;
    _sawNewLine = false;
    _state = _State.afterValue;
  }

  void _attach(JsonNode node) {
    final open = _open.last;
    switch (open.node) {
      case final ObjectNode object:
        open.key = open.nextKey!;
        open.nextKey = null;
        object.fields[open.key!] = node;
      case final ListNode list:
        list.items.add(node);
      case StringNode() || LiteralNode():
        break;
    }
    open.last = node;
  }

  /// Marks the last string or literal as complete, now that it surely ended.
  void _completeLast() {
    final open = _open.last;
    final last = open.last;
    if (last == null || last is ObjectNode || last is ListNode) return;
    last.complete = true;
    open
      ..put(last.value)
      ..last = null;
  }

  // Strings and keys in quotes.

  /// Each quote that can open a string, and the one that closes it.
  static const _closers = {
    0x22: 0x22, // "
    0x27: 0x27, // '
    0x201C: 0x201D, // “ ”
    0x201D: 0x201D, // ” ”
    0x2018: 0x2019, // ‘ ’
  };

  final StringBuffer _keyBuffer = StringBuffer();
  late StringBuffer _string;
  bool _isKey = false;
  int _closer = 0;
  int _tokenStart = 0;
  bool _afterReturn = false;
  int _hexDigits = 0;
  int _hexValue = 0;

  void _startString(int quote, StringBuffer buffer, {required bool isKey}) {
    _string = buffer;
    _isKey = isKey;
    _closer = _closers[quote]!;
    _tokenStart = _offset;
    _afterReturn = false;
    _state = _State.string;
  }

  void _readString(int c) {
    if (c == _closer) {
      if (c != _doubleQuote) {
        _repair(
          c == _singleQuote ? RepairRule.singleQuotes : RepairRule.curlyQuotes,
          _tokenStart,
          _offset + 1,
          _stringPath(),
        );
      }
      if (_isKey) {
        _open.last.nextKey = _string.toString();
        _state = _State.colon;
      } else {
        _afterValue();
      }
      return;
    }
    if (c == _backslash) {
      _afterReturn = false;
      _state = _State.escape;
      return;
    }
    if (c < 0x20) {
      if (c != _newLine && c != _return) {
        return _fail(
          _stringPath(),
          c == 0x09
              ? 'unescaped tab inside the string'
              : 'unescaped control character inside the string',
          _offset,
        );
      }
      // Windows line breaks are two characters but one mistake.
      if (!(c == _newLine && _afterReturn)) {
        _repair(RepairRule.rawLineBreak, _offset, _offset + 1, _stringPath());
      }
    }
    _afterReturn = c == _return;
    _string.writeCharCode(c);
  }

  void _readEscape(int c) {
    final char = switch (c) {
      0x6E => 0x0A, // n
      0x74 => 0x09, // t
      0x72 => 0x0D, // r
      0x62 => 0x08, // b
      0x66 => 0x0C, // f
      _doubleQuote || _backslash || _slash => c,
      _singleQuote when _closer == _singleQuote => c,
      _ => null,
    };
    if (c == 0x75) {
      _hexDigits = 0;
      _hexValue = 0;
      _state = _State.unicode;
    } else if (char == null) {
      _fail(
        _stringPath(),
        'invalid escape "\\${String.fromCharCode(c)}" inside the string',
        _offset - 1,
      );
    } else {
      _string.writeCharCode(char);
      _state = _State.string;
    }
  }

  void _readUnicode(int c) {
    final digit = switch (c) {
      >= 0x30 && <= 0x39 => c - 0x30,
      >= 0x41 && <= 0x46 => c - 0x41 + 10,
      >= 0x61 && <= 0x66 => c - 0x61 + 10,
      _ => null,
    };
    if (digit == null) {
      return _fail(
        _stringPath(),
        r'invalid "\u" escape inside the string',
        _offset - _hexDigits - 2,
      );
    }
    _hexValue = _hexValue * 16 + digit;
    if (++_hexDigits == 4) {
      _string.writeCharCode(_hexValue);
      _state = _State.string;
    }
  }

  String _stringPath() => _isKey ? _openPath() : _path();

  void _readBareKey(int c) {
    if (_isKeyPart(c)) {
      _keyBuffer.writeCharCode(c);
      return;
    }
    _repair(RepairRule.unquotedKey, _tokenStart, _offset, _openPath());
    _open.last.nextKey = _keyBuffer.toString();
    _state = _State.colon;
    _readBetween(c);
  }

  // Numbers, true, false, null, and words that should have been in quotes.

  final StringBuffer _word = StringBuffer();
  static final _number = RegExp(r'^-?(0|[1-9]\d*)(\.\d+)?([eE][+-]?\d+)?$');

  void _readWord(int c) {
    final ends =
        _isSpace(c) ||
        c == _comma ||
        c == _colon ||
        c == _closeBrace ||
        c == _closeBracket ||
        c == _openBrace ||
        c == _openBracket ||
        c == _slash ||
        c == _hash ||
        c == _backtick ||
        _closers.containsKey(c);
    if (!ends) {
      _word.writeCharCode(c);
      return;
    }
    final word = _word.toString();
    final Object? value;
    switch (word) {
      case 'true' || 'false' || 'null':
        value = jsonDecode(word);
      case 'True' || 'False' || 'None':
        value = word == 'None' ? null : word == 'True';
        _repair(RepairRule.pythonLiteral, _tokenStart, _offset, _nextPath());
      default:
        if (!_number.hasMatch(word)) {
          final first = word.codeUnitAt(0);
          final numeric =
              first >= 0x30 && first <= 0x39 ||
              first == 0x2D || // -
              first == 0x2B || // +
              first == 0x2E; // .
          return _fail(
            _nextPath(),
            numeric
                ? 'invalid number "$word"'
                : 'text without quotes, starting with "$word"',
            _tokenStart,
          );
        }
        value = jsonDecode(word);
    }
    _completeLast();
    _attach(LiteralNode()..value = value);
    _afterValue();
    _readBetween(c);
  }

  // Comments.

  int _commentStart = 0;
  int _lastInComment = 0;
  _State _afterComment = _State.key;

  void _readSlash(int c) {
    if (c == _slash) {
      _state = _State.lineComment;
    } else if (c == _star) {
      _state = _State.blockComment;
    } else {
      _fail(_openPath(), 'unexpected "/"', _commentStart);
    }
  }

  void _endComment(int end) {
    _repair(RepairRule.comment, _commentStart, end, _openPath());
    _sawGap = true;
    _sawNewLine |= _state == _State.lineComment;
    _state = _afterComment;
  }

  // Reporting.

  void _repair(RepairRule rule, int start, int end, [String path = r'$']) =>
      repairs.add(Repair(rule, path, start: start, end: end));

  void _fail(String path, String message, int offset) =>
      _issue = Issue(path, message, offset: offset);

  /// The path of the innermost open object or list.
  String _openPath() => [
    r'$',
    for (final open in _open.take(_open.length - 1)) open.lastSegment,
  ].join();

  /// The path of the value being read, or read last.
  String _path() => _openPath() + _open.last.lastSegment;

  /// The path of the value about to start.
  String _nextPath() => _openPath() + _open.last.nextSegment;
}

/// Where the parser is.
enum _State {
  /// Before or after the object.
  outside,

  /// After `{`.
  key,

  /// After a comma in an object.
  keyAfterComma,

  /// After a key.
  colon,

  /// After a colon.
  value,

  /// After `[`.
  item,

  /// After a comma in a list.
  itemAfterComma,

  /// After a value, where a comma or a closing bracket belongs.
  afterValue,

  /// Inside a key or value in quotes.
  string,

  /// After a backslash.
  escape,

  /// Inside the four digits of a `\u` escape.
  unicode,

  /// Inside a number, `true`, or any other text without quotes.
  word,

  /// Inside a key without quotes.
  bareKey,

  /// After a `/`, which may start a comment.
  slash,

  /// Inside a `//` or `#` comment.
  lineComment,

  /// Inside a `/* */` comment.
  blockComment,
}

/// An object or list that has not been closed yet.
final class _Open {
  _Open(this.node);

  final JsonNode node;

  /// The key of the last value in an object.
  String? key;

  /// The key just read, whose value has not started.
  String? nextKey;

  /// The last value, until it is certain to have ended.
  JsonNode? last;

  bool get isObject => node is ObjectNode;

  String get lastSegment => switch (node) {
    final ListNode list when list.items.isNotEmpty =>
      '[${list.items.length - 1}]',
    ObjectNode() => _segment(nextKey ?? key),
    _ => '',
  };

  String get nextSegment => switch (node) {
    final ListNode list => '[${list.items.length}]',
    _ => _segment(nextKey),
  };

  static final _plainKey = RegExp(r'^[A-Za-z_$][\w$]*$');

  static String _segment(String? key) => switch (key) {
    null => '',
    _ when _plainKey.hasMatch(key) => '.$key',
    _ => '[${jsonEncode(key)}]',
  };

  /// Adds a finished value, or an object or list that has just opened.
  void put(Object? value) {
    switch (node) {
      case final ObjectNode object:
        object.value[key!] = value;
      case final ListNode list:
        list.value.add(value);
      case StringNode() || LiteralNode():
        break;
    }
  }
}

const _newLine = 0x0A;
const _return = 0x0D;
const _doubleQuote = 0x22;
const _hash = 0x23;
const _singleQuote = 0x27;
const _star = 0x2A;
const _comma = 0x2C;
const _slash = 0x2F;
const _colon = 0x3A;
const _less = 0x3C;
const _openBracket = 0x5B;
const _backslash = 0x5C;
const _closeBracket = 0x5D;
const _backtick = 0x60;
const _openBrace = 0x7B;
const _closeBrace = 0x7D;

bool _isSpace(int c) => c == 0x20 || c == 0x09 || c == _newLine || c == _return;

bool _isKeyStart(int c) =>
    c >= 0x41 && c <= 0x5A || // A-Z
    c >= 0x61 && c <= 0x7A || // a-z
    c == 0x5F || // _
    c == 0x24; // $

bool _isKeyPart(int c) =>
    _isKeyStart(c) || c >= 0x30 && c <= 0x39 || c == 0x2D; // 0-9 and -
