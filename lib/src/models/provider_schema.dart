/// Rewrites of a JSON Schema for providers that accept only part of the
/// language. The reply is always checked against the original.
library;

/// [schema] for OpenAI's strict mode, or null if it cannot be written there.
///
/// Strict mode wants every field to be required, so a field that may be
/// missing must accept null instead. One that may be missing but never null
/// has no equivalent.
Map<String, Object?>? openAIStrictSchema(Map<String, Object?> schema) {
  for (final (:value, :required) in _properties(schema)) {
    if (!required && !_allowsNull(value)) return null;
    if (openAIStrictSchema(value) == null) return null;
  }
  if (schema['items'] case final Map<Object?, Object?> items) {
    if (openAIStrictSchema(items.cast()) == null) return null;
  }
  return _rewrite(schema, (node) {
    if (node['properties'] case final Map<String, Object?> properties) {
      node['required'] = [...properties.keys];
    }
    return node;
  });
}

/// [schema] for Anthropic, which rejects number limits and most list limits.
Map<String, Object?> anthropicSchema(Map<String, Object?> schema) =>
    _rewrite(schema, (node) {
      const rejected = {'minimum', 'maximum', 'maxItems'};
      // Accepted but not enforced, so they would only mislead.
      const ignored = {'minLength', 'maxLength'};
      node.removeWhere(
        (key, _) => rejected.contains(key) || ignored.contains(key),
      );
      // Only 0 and 1 are accepted.
      if (node['minItems'] case final num least when least > 1) {
        node['minItems'] = 1;
      }
      return _splitNullableEnum(node);
    });

/// [schema] for Gemini, whose enums may hold only strings and numbers.
Map<String, Object?> geminiSchema(Map<String, Object?> schema) =>
    _rewrite(schema, _splitNullableEnum);

/// Copies [schema] with [change] made to it and to every schema inside it.
///
/// Closes every object, which OpenAI and Anthropic insist on, and drops the
/// notes that are not for the model, such as `$comment` and `examples`.
Map<String, Object?> _rewrite(
  Map<String, Object?> schema,
  Map<String, Object?> Function(Map<String, Object?> node) change,
) {
  Map<String, Object?> inner(Object? value) =>
      _rewrite((value! as Map<Object?, Object?>).cast(), change);
  const dropped = {r'$schema', r'$id', r'$comment', 'default', 'examples'};
  final isObject = _types(schema).contains('object');
  return change({
    for (final MapEntry(:key, :value) in schema.entries)
      if (!dropped.contains(key))
        key: switch (key) {
          'properties' => {
            for (final MapEntry(:key, :value)
                in (value! as Map<Object?, Object?>).entries)
              key! as String: inner(value),
          },
          'items' => inner(value),
          _ => value,
        },
    if (isObject) ...{
      if (schema['properties'] == null) 'properties': <String, Object?>{},
      'additionalProperties': false,
    },
  });
}

/// Writes an enum that allows null as a choice between the enum and null.
Map<String, Object?> _splitNullableEnum(Map<String, Object?> node) {
  final values = node['enum'];
  if (values is! List<Object?> || !values.contains(null)) return node;
  const notes = {'title', 'description'};
  return {
    for (final MapEntry(:key, :value) in node.entries)
      if (notes.contains(key)) key: value,
    'anyOf': [
      {
        for (final MapEntry(:key, :value) in node.entries)
          if (!notes.contains(key)) key: value,
        'type': _types(node).firstWhere((type) => type != 'null'),
        'enum': [...values.nonNulls],
      },
      {'type': 'null'},
    ],
  };
}

List<Object?> _types(Map<String, Object?> schema) => switch (schema['type']) {
  final List<Object?> types => types,
  final type => [type],
};

bool _allowsNull(Map<String, Object?> schema) {
  final values = schema['enum'];
  return _types(schema).contains('null') &&
      (values is! List<Object?> || values.contains(null));
}

Iterable<({Map<String, Object?> value, bool required})> _properties(
  Map<String, Object?> schema,
) sync* {
  final required = schema['required'] as List<Object?>? ?? const [];
  if (schema['properties'] case final Map<Object?, Object?> properties) {
    for (final MapEntry(:key, :value) in properties.entries) {
      yield (
        value: (value! as Map<Object?, Object?>).cast(),
        required: required.contains(key),
      );
    }
  }
}
