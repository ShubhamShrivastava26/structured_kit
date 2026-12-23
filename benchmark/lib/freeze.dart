/// A fingerprint of everything that decides a score, taken before the
/// held-back replies are scored.
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

final freezeFile = File('results/frozen.json');

/// The parser, validation and retry code, then the scorer and right answers.
const _frozen = [
  '../lib/src/issue.dart',
  '../lib/src/repair.dart',
  '../lib/src/engine',
  '../lib/src/parse',
  '../lib/src/shape',
  'lib/kit_run.dart',
  'lib/prompts.dart',
  'lib/records.dart',
  'lib/schema_check.dart',
  'lib/schemas.dart',
  'lib/scoring.dart',
  'lib/tools.dart',
];

/// The SHA-256 of each frozen file as it is now.
Map<String, String> fingerprint() {
  final files = [
    for (final path in _frozen)
      if (FileSystemEntity.isDirectorySync(path))
        ...Directory(path).listSync(recursive: true).whereType<File>()
      else
        File(path),
  ]..sort((a, b) => a.path.compareTo(b.path));
  return {
    for (final file in files)
      file.path.replaceFirst('../', 'package/'):
          '${sha256.convert(
            // The same on Windows, where Git may change the line ends.
            utf8.encode(file.readAsStringSync().replaceAll('\r\n', '\n')),
          )}',
  };
}

/// The files that differ from [freezeFile].
List<String> changedSinceFreeze() {
  if (!freezeFile.existsSync()) return ['nothing is frozen yet'];
  final json =
      jsonDecode(freezeFile.readAsStringSync()) as Map<String, Object?>;
  final before = json['files']! as Map<String, Object?>;
  final now = fingerprint();
  return [
    for (final path in {...before.keys, ...now.keys})
      if (before[path] != now[path]) path,
  ];
}

/// Throws unless the code is exactly what was frozen.
void checkFrozen() {
  final changed = changedSinceFreeze();
  if (changed.isNotEmpty) {
    throw StateError(
      'The held-back replies are only for frozen code. Changed: '
      '${changed.join(', ')}',
    );
  }
}
