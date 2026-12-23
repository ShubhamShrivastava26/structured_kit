import 'dart:io';

// The parser is not part of the public API.
// ignore: implementation_imports
import 'package:structured_kit/src/parse/json_parser.dart';
import 'package:structured_kit_benchmark/failures.dart';
import 'package:structured_kit_benchmark/reply.dart';
import 'package:structured_kit_benchmark/schemas.dart';
import 'package:test/test.dart';

/// Causes the separate failure counter treats as impossible to repair.
const _fatal = {
  'ends inside the object',
  'missing comma',
  'unescaped quote in a string',
  'unquoted text value',
  'malformed number',
};

void main() {
  test('the parser and the failure counter agree on every reply', () {
    for (final reply in readReplies(Directory('replies/rules'))) {
      final causes = failureCauses(
        reply.text,
        schemas[reply.json['schema']]!,
        cutOff: false,
      );
      final parser = JsonParser()
        ..add(reply.text)
        ..close();
      final id = '${reply.model} ${reply.mode.name} ${reply.promptId}';

      expect(parser.issue != null, causes.any(_fatal.contains), reason: id);
      if (parser.issue != null) continue;
      expect(
        parser.repairs.map((r) => r.rule.label).toSet(),
        causes.intersection({
          'code fence',
          'text around the object',
          'thinking tags',
          'trailing comma',
          'comment',
          'single quotes',
          'curly quotes',
          'unquoted key',
          'Python literal',
        }),
        reason: id,
      );
    }
  });
}
