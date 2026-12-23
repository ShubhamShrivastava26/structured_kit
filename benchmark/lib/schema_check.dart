/// The ways [value] breaks [schema], as `path: kind of problem`.
///
/// Written separately from the package so that the benchmark does not use the
/// package to judge itself. It covers only the keywords in `schemas.dart`.
List<String> schemaProblems(
  Object? value,
  Map<String, Object?> schema, [
  String path = r'$',
]) {
  final types = switch (schema['type']) {
    final String type => [type],
    final List<Object?> types => types.cast<String>(),
    _ => throw ArgumentError.value(schema, 'schema'),
  };
  if (!types.any((type) => _hasType(value, type))) {
    return ['$path: wrong type'];
  }
  final allowed = schema['enum'] as List<Object?>?;
  if (allowed != null && !allowed.contains(value)) {
    return ['$path: value not allowed'];
  }
  switch (value) {
    case final num number:
      final min = schema['minimum'] as num?;
      final max = schema['maximum'] as num?;
      return [
        if (min != null && number < min || max != null && number > max)
          '$path: out of range',
      ];
    case final List<Object?> list:
      final items = schema['items']! as Map<String, Object?>;
      return [
        if (list.length < (schema['minItems'] as int? ?? 0)) '$path: too short',
        for (final (i, item) in list.indexed)
          ...schemaProblems(item, items, '$path[$i]'),
      ];
    case final Map<String, Object?> map:
      final properties = (schema['properties']! as Map<String, Object?>)
          .cast<String, Map<String, Object?>>();
      final required = (schema['required']! as List<Object?>).cast<String>();
      return [
        for (final name in required)
          if (!map.containsKey(name)) '$path.$name: missing',
        for (final MapEntry(:key, value: item) in map.entries)
          if (properties[key] case final property?)
            ...schemaProblems(item, property, '$path.$key')
          else
            '$path.$key: extra field',
      ];
    default:
      return const [];
  }
}

bool _hasType(Object? value, String type) => switch (type) {
  'string' => value is String,
  'integer' => value is num && value == value.truncateToDouble(),
  'number' => value is num,
  'boolean' => value is bool,
  'array' => value is List,
  'object' => value is Map,
  'null' => value == null,
  _ => throw ArgumentError.value(type, 'type'),
};
