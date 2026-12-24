// The code in doc/repairs.md. guides_test.dart checks that they match.

import 'package:structured_kit/structured_kit.dart';

import 'describing_data.dart';

void showRepairs(String reply) {
  final result = address.parse(reply);
  for (final repair in result.repairs) {
    final original = reply.substring(repair.start, repair.end);
    print('${repair.rule.label} at ${repair.path}: $original');
  }
}

void logRepairs(StructuredResult<Object?> result) {
  if (result.repairs.isEmpty) return;
  final rules = {for (final repair in result.repairs) repair.rule.label};
  print('Repaired: ${rules.join(', ')}');
}
