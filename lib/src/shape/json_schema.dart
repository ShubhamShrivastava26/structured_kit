part of 'shape.dart';

/// Keywords that describe a value and check nothing.
const _notes = {
  'title',
  'description',
  'default',
  'examples',
  r'$schema',
  r'$id',
  r'$comment',
};

/// The keywords that mean something for each type.
const _keywords = {
  'string': {'enum', 'minLength', 'maxLength'},
  'integer': {'minimum', 'maximum'},
  'number': {'minimum', 'maximum'},
  'boolean': <String>{},
  'array': {'items', 'minItems', 'maxItems'},
  'object': {'properties', 'required', 'additionalProperties'},
};

ObjectShape<T> _objectFromSchema<T>(
  Map<String, Object?> schema,
  String path,
  T Function(Map<String, dynamic> json) decode,
) {
  final (:type, :nullable) = _typeOf(schema, path);
  if (path == r'$' && (type != 'object' || nullable)) {
    throw _bad(schema['type'], path, 'type', 'the top level must be an object');
  }
  final properties = _keyword<Map<Object?, Object?>>(
    schema,
    path,
    'properties',
  );
  final required = _keyword<List<Object?>>(schema, path, 'required') ?? [];
  for (final name in required) {
    if (properties == null || !properties.containsKey(name)) {
      throw _bad(name, path, 'required', 'is not in properties');
    }
  }
  final extra = _keyword<bool>(schema, path, 'additionalProperties') ?? true;
  return ObjectShape._(
    [
      if (properties != null)
        for (final MapEntry(key: name as String, value: property)
            in properties.entries)
          Field<Object?>._(
            name,
            _shapeFromSchema(property, path + keySegment(name)),
            null,
            required: required.contains(name),
          ),
    ],
    decode,
    allowExtra: extra,
    schema: schema,
  );
}

Shape<Object?> _shapeFromSchema(Object? json, String path) {
  if (json is! Map<Object?, Object?>) {
    throw ArgumentError.value(json, path, 'expected a JSON Schema object');
  }
  final schema = json.cast<String, Object?>();
  final (:type, :nullable) = _typeOf(schema, path);

  int? count(String name) {
    final value = _keyword<num>(schema, path, name);
    if (value != null && (value < 0 || value != value.truncate())) {
      throw _bad(value, path, name, 'must be a whole number, 0 or more');
    }
    return value?.toInt();
  }

  var allowsNull = nullable;
  final Shape<Object?> shape;
  switch (type) {
    case 'string':
      final values = _keyword<List<Object?>>(schema, path, 'enum');
      if (values != null) {
        // By the JSON Schema rules, both keywords must allow null.
        allowsNull = nullable && values.contains(null);
        if (values.any((v) => v is! String && !(v == null && nullable))) {
          throw _bad(values, path, 'enum', 'must hold only strings');
        }
      }
      shape = Shape.string(
        minLength: count('minLength'),
        maxLength: count('maxLength'),
        allowed: values?.whereType<String>().toList(),
      );
    case 'integer' || 'number':
      final min = _keyword<num>(schema, path, 'minimum');
      final max = _keyword<num>(schema, path, 'maximum');
      shape = type == 'integer'
          ? _IntegerShape(min, max)
          : _NumberShape(min, max);
    case 'boolean':
      shape = Shape.boolean();
    case 'array':
      if (!schema.containsKey('items')) {
        throw _bad(null, path, 'items', 'is needed for an array');
      }
      shape = Shape.list(
        _shapeFromSchema(schema['items'], '$path[]'),
        minItems: count('minItems'),
        maxItems: count('maxItems'),
      );
    default:
      shape = _objectFromSchema<Object?>(schema, path, (json) => json);
  }
  return allowsNull ? _NullableShape<Object?>(shape) : shape;
}

/// Reads `type`, and throws if [schema] has a keyword that does not fit it.
({String type, bool nullable}) _typeOf(
  Map<String, Object?> schema,
  String path,
) {
  final json = schema['type'];
  final types = json is List ? [...json] : [json];
  final nullable = types.length == 2 && types.remove('null');
  final type = types.length == 1 ? types.single : null;
  final keywords = _keywords[type];
  // Check the other keywords first: `$ref` or `anyOf` explains a missing type.
  for (final key in schema.keys) {
    if (key == 'type' || _notes.contains(key)) continue;
    final known = _keywords.values.any((names) => names.contains(key));
    if (!known) throw _bad(schema[key], path, key, 'is not supported');
    if (keywords != null && !keywords.contains(key)) {
      throw _bad(schema[key], path, key, 'does not apply to type $type');
    }
  }
  if (keywords == null) {
    throw _bad(
      json,
      path,
      'type',
      'must be one of ${_keywords.keys.join(', ')}, alone or with null',
    );
  }
  return (type: type! as String, nullable: nullable);
}

/// The value of keyword [name], or null if the schema does not have it.
V? _keyword<V extends Object>(
  Map<String, Object?> schema,
  String path,
  String name,
) {
  if (!schema.containsKey(name)) return null;
  final value = schema[name];
  if (value is V) return value;
  throw _bad(value, path, name, 'has a value of the wrong type');
}

ArgumentError _bad(
  Object? value,
  String path,
  String keyword,
  String problem,
) => ArgumentError.value(value, 'schema', '"$keyword" at $path $problem');
