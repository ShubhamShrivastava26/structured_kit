part of 'shape.dart';

/// Describes an object, and reads replies that should contain one.
///
/// Create it with [Shape.object] or [Shape.fromJsonSchema].
final class ObjectShape<T> extends Shape<T> {
  ObjectShape._(
    List<Field<Object?>> fields,
    this._build, {
    String? Function(T value)? check,
    bool allowExtra = false,
    Map<String, Object?>? schema,
  }) : _fields = {for (final field in fields) field.name: field},
       _check = check,
       _allowExtra = allowExtra,
       _schema = schema,
       super._() {
    if (_fields.length != fields.length) {
      final names = <String>{};
      final repeated = fields.firstWhere((field) => !names.add(field.name));
      throw ArgumentError.value(
        repeated.name,
        'fields',
        'two fields have the same name',
      );
    }
  }

  factory ObjectShape._typed(
    List<Field<Object?>> fields,
    T Function(ReadField read) build,
    String? Function(T value)? check,
  ) {
    final declared = {...fields};
    return ObjectShape._(fields, (values) {
      F read<F>(Field<F> field) {
        if (!declared.contains(field)) throw _UndeclaredField(field.name);
        return values[field.name] as F;
      }

      return build(read);
    }, check: check);
  }

  final Map<String, Field<Object?>> _fields;
  final T Function(Map<String, Object?> values) _build;
  final String? Function(T value)? _check;
  final bool _allowExtra;

  /// The schema this shape was made from, if any.
  final Map<String, Object?>? _schema;

  /// Reads [reply], repairing common mistakes.
  ///
  /// It does not throw for anything in the reply. Problems are listed in
  /// [Rejected.issues].
  ParseResult<T> parse(String reply) {
    final parser = JsonParser()
      ..add(reply)
      ..close();
    return readReply(this, parser);
  }

  @override
  Map<String, Object?> toJsonSchema() =>
      _schema ??
      {
        'type': 'object',
        'properties': {
          for (final field in _fields.values) field.name: field._toJsonSchema(),
        },
        'required': [
          for (final field in _fields.values)
            if (field._required) field.name,
        ],
        'additionalProperties': false,
      };

  @override
  T? _read(JsonNode node, String path, List<Issue> issues) {
    if (node is! ObjectNode) {
      if (node.complete || node is ListNode) {
        issues.add(Issue(path, 'expected object, got ${_show(node)}'));
      }
      return null;
    }
    final before = issues.length;
    final values = <String, Object?>{};
    for (final Field(:name, :_shape, :_required) in _fields.values) {
      final child = node.fields[name];
      if (child != null) {
        values[name] = _shape._read(child, path + keySegment(name), issues);
      } else if (_required && node.complete) {
        issues.add(Issue(path + keySegment(name), 'missing required field'));
      }
    }
    for (final name in node.fields.keys) {
      if (_fields.containsKey(name)) continue;
      if (_allowExtra) {
        values[name] = node.value[name];
      } else {
        issues.add(Issue(path + keySegment(name), 'unexpected field'));
      }
    }
    if (!node.complete || issues.length > before) return null;

    try {
      final value = _build(values);
      final problem = _check?.call(value);
      if (problem == null) return value;
      issues.add(Issue(path, problem));
    } on _UndeclaredField {
      // A mistake in the app, which a retry cannot fix.
      rethrow;
    } catch (error) {
      final text = '$error'.replaceAll(RegExp(r'\s+'), ' ').trim();
      issues.add(Issue(path, 'could not build the value: $text'));
    }
    return null;
  }

  @override
  JsonNode _freeze(JsonNode node) {
    if (node.complete || node is! ObjectNode) return super._freeze(node);
    final copy = ObjectNode();
    for (final Field(:name, :_shape) in _fields.values) {
      final child = node.fields[name];
      if (child != null) copy.fields[name] = _shape._freeze(child);
    }
    return copy;
  }

  Field<Object?> _declared(Field<Object?> field) =>
      _fields[field.name] ?? (throw _UndeclaredField(field.name));
}

/// Thrown when an app asks for a field that the shape does not have.
final class _UndeclaredField extends ArgumentError {
  _UndeclaredField(String name)
    : super.value(name, 'field', 'is not one of the fields of this shape');
}
