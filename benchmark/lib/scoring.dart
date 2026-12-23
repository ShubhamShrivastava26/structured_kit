import 'dart:math';

import 'schema_check.dart';
import 'schemas.dart';

/// How a value read from a reply was judged.
enum Verdict {
  /// Nothing was read, or it breaks the schema.
  invalid,

  /// It matches the schema, but a field differs from the right answer.
  wrongField,

  /// It matches the schema and every field is right.
  correct;

  bool get isValid => this != invalid;
}

/// Judges [value], which is null if nothing was read.
Verdict judge(Object? value, String schemaName, Map<String, Object?> expected) {
  if (value == null || schemaProblems(value, schemas[schemaName]!).isNotEmpty) {
    return Verdict.invalid;
  }
  return sameValue(value, expected) ? Verdict.correct : Verdict.wrongField;
}

/// Whether [a] and [b] hold the same JSON. Text must match exactly. A missing
/// field equals one that is null, and 25 equals 25.0.
bool sameValue(Object? a, Object? b) => switch ((a, b)) {
  (final Map<Object?, Object?> a, final Map<Object?, Object?> b) => {
    ...a.keys,
    ...b.keys,
  }.every((key) => sameValue(a[key], b[key])),
  (final List<Object?> a, final List<Object?> b) =>
    a.length == b.length &&
        Iterable<int>.generate(a.length).every((i) => sameValue(a[i], b[i])),
  _ => a == b,
};

/// The 95% Wilson interval for [count] of [total], in percent.
(double low, double high) wilson(int count, int total) {
  const z = 1.959964;
  final p = count / total;
  final scale = 1 + z * z / total;
  final middle = (p + z * z / (2 * total)) / scale;
  final margin =
      z * sqrt(p * (1 - p) / total + z * z / (4 * total * total)) / scale;
  return (max(0, middle - margin) * 100, min(1, middle + margin) * 100);
}
