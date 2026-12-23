import 'schema_check.dart';

/// Every reason [text] is not a clean reply for [schema], or an empty set.
///
/// This is a simple reader used only for counting. It does not use the
/// package's parser, so the two can be compared.
Set<String> failureCauses(
  String text,
  Map<String, Object?> schema, {
  required bool cutOff,
}) {
  final reader = _Reader(text);
  final value = reader.read();
  return {
    if (cutOff) 'cut off by the token limit',
    ...reader.causes,
    if (value case final Map<String, Object?> object when reader.finished)
      if (object.containsKey('properties') && object.containsKey('type'))
        'copied the schema'
      else
        for (final problem in schemaProblems(object, schema))
          'schema: ${problem.split(': ').last}',
  };
}

/// Thrown to stop reading at a mistake that has no single clear meaning.
class _Stop implements Exception {}

class _Reader {
  _Reader(this.text);

  final String text;
  final causes = <String>{};
  var finished = false;
  var _at = 0;

  static const _quotes = {'"': '"', "'": "'", '“': '”', '”': '”', '‘': '’'};

  String get _next => _at < text.length ? text[_at] : '';

  Never _stop(String cause) {
    causes.add(cause);
    throw _Stop();
  }

  Object? read() {
    final start = text.indexOf('{');
    if (start < 0) {
      causes.add('no object');
      return null;
    }
    _around(text.substring(0, start));
    _at = start;
    try {
      final value = _value();
      finished = true;
      _around(text.substring(_at));
      return value;
    } on _Stop {
      return null;
    }
  }

  void _around(String outside) {
    if (outside.contains('```')) causes.add('code fence');
    if (outside.contains(RegExp('</?think'))) causes.add('thinking tags');
    final rest = outside.replaceAll(RegExp(r'```\w*'), '').trim();
    if (rest.isNotEmpty) causes.add('text around the object');
  }

  void _space() {
    while (_at < text.length) {
      if (' \t\r\n'.contains(_next)) {
        _at++;
      } else if (text.startsWith('//', _at) || _next == '#') {
        causes.add('comment');
        final end = text.indexOf('\n', _at);
        _at = end < 0 ? text.length : end;
      } else if (text.startsWith('/*', _at)) {
        causes.add('comment');
        final end = text.indexOf('*/', _at);
        _at = end < 0 ? text.length : end + 2;
      } else {
        return;
      }
    }
    _stop('ends inside the object');
  }

  Object? _value() {
    _space();
    final c = _next;
    if (c == '{') return _object();
    if (c == '[') return _list();
    if (_quotes.containsKey(c)) return _string();
    final word = RegExp(r'[^\s,\]}:]+').matchAsPrefix(text, _at)?.group(0);
    if (word == null) _stop('missing value');
    _at += word.length;
    if (_at == text.length) _stop('ends inside the object');
    switch (word) {
      case 'true':
        return true;
      case 'false':
        return false;
      case 'null':
        return null;
      case 'True' || 'False' || 'None':
        causes.add('Python literal');
        return switch (word) {
          'True' => true,
          'False' => false,
          _ => null,
        };
    }
    if (RegExp(r'^-?(0|[1-9]\d*)(\.\d+)?([eE][+-]?\d+)?$').hasMatch(word)) {
      return num.parse(word);
    }
    _stop(
      word.startsWith(RegExp(r'[-+.\d]'))
          ? 'malformed number'
          : 'unquoted text value',
    );
  }

  String _string() {
    final open = _next;
    if (open == "'") causes.add('single quotes');
    if ('“”‘'.contains(open)) causes.add('curly quotes');
    final close = _quotes[open]!;
    _at++;
    final out = StringBuffer();
    while (true) {
      if (_at >= text.length) _stop('ends inside the object');
      final c = _next;
      _at++;
      if (c == close) return out.toString();
      if (c == r'\') {
        if (_at >= text.length) _stop('ends inside the object');
        final e = _next;
        _at++;
        if (e == 'u') {
          final hex = RegExp('[0-9a-fA-F]{4}').matchAsPrefix(text, _at);
          if (hex == null) _stop('bad escape');
          _at += 4;
          out.writeCharCode(int.parse(hex.group(0)!, radix: 16));
        } else {
          const plain = {
            'n': '\n', 't': '\t', 'r': '\r', 'b': '\b', 'f': '\f', //
            '"': '"', r'\': r'\', '/': '/',
          };
          final char = plain[e] ?? (e == close ? e : null);
          if (char == null) _stop('bad escape');
          out.write(char);
        }
        continue;
      }
      if (c == '\n' || c == '\r') causes.add('raw line break in a string');
      out.write(c);
    }
  }

  /// Reads what follows an item. True when the list or object goes on.
  bool _more(String close, {required bool afterString}) {
    final gap = _at;
    _space();
    if (_next == close) {
      _at++;
      return false;
    }
    if (_next == ',') {
      _at++;
      _space();
      if (_next != close) return true;
      causes.add('trailing comma');
      _at++;
      return false;
    }
    // The closing code fence came before the last closing brackets.
    if (text.startsWith('```', _at)) _stop('ends inside the object');
    final newLine = text.substring(gap, _at).contains('\n');
    if ('}]'.contains(_next)) _stop('wrong closing bracket');
    if (afterString && !newLine) _stop('unescaped quote in a string');
    _stop('missing comma');
  }

  List<Object?> _list() {
    _at++;
    final out = <Object?>[];
    _space();
    if (_next == ']') {
      _at++;
      return out;
    }
    while (true) {
      final value = _value();
      out.add(value);
      if (!_more(']', afterString: value is String)) return out;
    }
  }

  Map<String, Object?> _object() {
    _at++;
    final out = <String, Object?>{};
    _space();
    if (_next == '}') {
      _at++;
      return out;
    }
    while (true) {
      _space();
      final String key;
      if (_quotes.containsKey(_next)) {
        key = _string();
      } else {
        final word = RegExp(r'[A-Za-z_$][\w$-]*').matchAsPrefix(text, _at);
        if (word == null) _stop('missing key');
        causes.add('unquoted key');
        key = word.group(0)!;
        _at += key.length;
      }
      _space();
      if (_next != ':') _stop('missing colon');
      _at++;
      if (out.containsKey(key)) causes.add('repeated key');
      final value = _value();
      out[key] = value;
      if (!_more('}', afterString: value is String)) return out;
    }
  }
}
