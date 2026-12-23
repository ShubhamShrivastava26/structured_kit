part of 'shape.dart';

/// Reports what was expected, and what came if it is not the value itself.
typedef _Fail = void Function(String expected, [Object? got]);

/// A shape for one JSON value that is not a list or an object.
sealed class _ValueShape<T> extends Shape<T> {
  const _ValueShape() : super._();

  /// The value as a [T], or null after calling [fail] with what was expected.
  T? _convert(Object? value, _Fail fail);

  @override
  T? _read(JsonNode node, String path, List<Issue> issues) {
    final container = node is ObjectNode || node is ListNode;
    if (!node.complete && !container) return null;
    return _convert(container ? node : node.value, (expected, [got]) {
      issues.add(Issue(path, 'expected $expected, got ${got ?? _show(node)}'));
    });
  }
}

final class _StringShape extends _ValueShape<String> {
  _StringShape(this._min, this._max, List<String>? allowed)
    : _allowed = allowed == null ? null : List.unmodifiable(allowed) {
    _checkLimits(_min, _max, 'Length');
    if (allowed != null && allowed.isEmpty) {
      throw ArgumentError.value(allowed, 'allowed', 'must not be empty');
    }
  }

  final int? _min;
  final int? _max;
  final List<String>? _allowed;

  @override
  Map<String, Object?> toJsonSchema() => {
    'type': 'string',
    'enum': ?_allowed,
    'minLength': ?_min,
    'maxLength': ?_max,
  };

  @override
  String? _convert(Object? value, _Fail fail) {
    if (value is! String) {
      fail('string');
    } else if (_allowed != null && !_allowed.contains(value)) {
      fail(_oneOf(_allowed));
    } else {
      // JSON Schema counts whole characters, so most emoji count once.
      final length = value.runes.length;
      final problem = _outside(length, _min, _max);
      if (problem == null) return value;
      fail('$problem characters', length);
    }
    return null;
  }

  @override
  String? _peek(JsonNode node) =>
      node is StringNode && !node.complete && _allowed == null
      ? node.value
      : super._peek(node);

  @override
  JsonNode _freeze(JsonNode node) => node is StringNode && !node.complete
      ? (StringNode()..buffer.write(node.value))
      : super._freeze(node);
}

final class _IntegerShape extends _ValueShape<int> {
  _IntegerShape(this._min, this._max) {
    _checkLimits(_min, _max, '');
  }

  final num? _min;
  final num? _max;

  /// The largest whole number that a double holds exactly.
  static const _maxExact = 9007199254740991;

  /// There, every number is a double.
  static const _onJavaScript = identical(0, 0.0);

  @override
  Map<String, Object?> toJsonSchema() => {
    'type': 'integer',
    'minimum': ?_min,
    'maximum': ?_max,
  };

  @override
  int? _convert(Object? value, _Fail fail) {
    if (value is! num || value.isFinite && value % 1 != 0) {
      fail('integer');
    } else if ((value is! int || _onJavaScript) && value.abs() > _maxExact) {
      fail('a smaller integer');
    } else {
      final problem = _outside(value, _min, _max);
      if (problem == null) return value.toInt();
      fail(problem);
    }
    return null;
  }
}

final class _NumberShape extends _ValueShape<double> {
  _NumberShape(this._min, this._max) {
    _checkLimits(_min, _max, '');
  }

  final num? _min;
  final num? _max;

  @override
  Map<String, Object?> toJsonSchema() => {
    'type': 'number',
    'minimum': ?_min,
    'maximum': ?_max,
  };

  @override
  double? _convert(Object? value, _Fail fail) {
    if (value is! num) {
      fail('number');
    } else if (!value.isFinite) {
      // Something like 1e999 is valid JSON.
      fail('a smaller number');
    } else {
      final problem = _outside(value, _min, _max);
      if (problem == null) return value.toDouble();
      fail(problem);
    }
    return null;
  }
}

final class _BooleanShape extends _ValueShape<bool> {
  const _BooleanShape();

  @override
  Map<String, Object?> toJsonSchema() => {'type': 'boolean'};

  @override
  bool? _convert(Object? value, _Fail fail) {
    if (value is bool) return value;
    fail('boolean');
    return null;
  }
}

final class _EnumShape<E extends Enum> extends _ValueShape<E> {
  _EnumShape(List<E> values)
    : _values = {for (final value in values) value.name: value} {
    if (values.isEmpty) {
      throw ArgumentError.value(values, 'values', 'must not be empty');
    }
  }

  final Map<String, E> _values;

  @override
  Map<String, Object?> toJsonSchema() => {
    'type': 'string',
    'enum': _values.keys.toList(),
  };

  @override
  E? _convert(Object? value, _Fail fail) {
    final match = _values[value];
    if (match == null) fail(_oneOf(_values.keys));
    return match;
  }
}

/// A value of [_inner], or null.
final class _NullableShape<T> extends Shape<T?> {
  const _NullableShape(this._inner) : super._();

  final Shape<T> _inner;

  @override
  Map<String, Object?> toJsonSchema() {
    final schema = _inner.toJsonSchema();
    return {
      ...schema,
      'type': [schema['type'], 'null'],
      if (schema['enum'] case final List<Object?> values)
        'enum': [...values, null],
    };
  }

  static bool _isNull(JsonNode node) =>
      node is LiteralNode && node.complete && node.value == null;

  @override
  T? _read(JsonNode node, String path, List<Issue> issues) =>
      _isNull(node) ? null : _inner._read(node, path, issues);

  @override
  T? _peek(JsonNode node) => _isNull(node) ? null : _inner._peek(node);

  @override
  JsonNode _freeze(JsonNode node) => _inner._freeze(node);
}

final class _ListShape<T> extends Shape<List<T>> {
  _ListShape(this._items, this._min, this._max) : super._() {
    _checkLimits(_min, _max, 'Items');
  }

  final Shape<T> _items;
  final int? _min;
  final int? _max;

  @override
  Map<String, Object?> toJsonSchema() => {
    'type': 'array',
    'items': _items.toJsonSchema(),
    'minItems': ?_min,
    'maxItems': ?_max,
  };

  @override
  List<T>? _read(JsonNode node, String path, List<Issue> issues) {
    if (node is! ListNode) {
      if (node.complete || node is ObjectNode) {
        issues.add(Issue(path, 'expected list, got ${_show(node)}'));
      }
      return null;
    }
    final before = issues.length;
    final values = <T>[];
    for (final (i, item) in node.items.indexed) {
      final value = _items._read(item, '$path[$i]', issues);
      if (item.complete && issues.length == before) values.add(value as T);
    }
    if (!node.complete) return null;
    final count = node.items.length;
    if (_outside(count, _min, _max) case final problem?) {
      issues.add(Issue(path, 'expected $problem items, got $count'));
    }
    return issues.length == before ? values : null;
  }

  @override
  List<T>? _peek(JsonNode node) {
    if (node.complete || node is! ListNode) return super._peek(node);
    return [for (final item in node.items) ?_items._peek(item)];
  }

  @override
  JsonNode _freeze(JsonNode node) {
    if (node.complete || node is! ListNode) return super._freeze(node);
    return ListNode()..items.addAll(node.items.map(_items._freeze));
  }
}

/// `at least 1` or `at most 5` if [value] is outside the limits.
String? _outside(num value, num? min, num? max) {
  if (min != null && value < min) return 'at least $min';
  if (max != null && value > max) return 'at most $max';
  return null;
}

/// Throws if no value could ever pass. A [suffix] means the limits count
/// something, so they cannot be negative.
void _checkLimits(num? min, num? max, String suffix) {
  if (suffix.isNotEmpty) {
    if (min != null) RangeError.checkNotNegative(min.toInt(), 'min$suffix');
    if (max != null) RangeError.checkNotNegative(max.toInt(), 'max$suffix');
  }
  if (min != null && max != null && min > max) {
    throw ArgumentError.value(min, 'min$suffix', 'is above max$suffix ($max)');
  }
}

String _oneOf(Iterable<String> values) => values.length == 1
    ? jsonEncode(values.single)
    : 'one of ${values.map(jsonEncode).join(', ')}';

/// [node] in a few words, for a message.
String _show(JsonNode node) {
  switch (node) {
    case ObjectNode():
      return 'an object';
    case ListNode():
      return 'a list';
    case LiteralNode(:final value):
      return '$value';
    case StringNode(:final value):
      const most = 40;
      final runes = value.runes;
      return runes.length <= most
          ? jsonEncode(value)
          : jsonEncode('${String.fromCharCodes(runes.take(most))}...');
  }
}
