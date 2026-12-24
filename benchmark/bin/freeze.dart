// Writes results/frozen.json, which fixes the repair rules and the scorer
// before the held-back replies are scored. It will not write it twice.
//
//   dart run bin/freeze.dart
import 'dart:convert';
import 'dart:io';

import 'package:structured_kit_benchmark/freeze.dart';

void main() {
  if (freezeFile.existsSync()) {
    stderr.writeln('Already frozen in ${freezeFile.path}.');
    exitCode = 1;
    return;
  }
  final json = {
    'about':
        'SHA-256 of the code that decides a score, taken before the held-back '
        'replies were scored.',
    'date': DateTime.now().toUtc().toIso8601String(),
    'files': fingerprint(),
  };
  freezeFile.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(json)}\n',
  );
  stdout.writeln('Froze ${(json['files']! as Map).length} files.');
}
