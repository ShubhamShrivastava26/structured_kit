import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:structured_kit/structured_kit.dart';
import 'package:structured_kit/testing.dart';
import 'package:structured_kit_example/recipe.dart';
import 'package:structured_kit_example/sample.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('each sample shows what its button says', () async {
    Future<StructuredResult<Recipe>> run(SampleKind kind) async {
      final sample = await loadSample(kind);
      return StructuredKit(ReplayModel(sample.replies))
          .generate(Recipe.shape, prompt: sample.prompt);
    }

    final clean = await run(SampleKind.clean);
    expect((clean.repairs.length, clean.attempts), (0, 1));
    final broken = await run(SampleKind.broken);
    expect((broken.repairs.length, broken.attempts), (2, 1));
    final retried = await run(SampleKind.retry);
    expect(retried.attempts, 2);
  });

  test('the samples are the replies saved by the benchmark', () {
    for (final kind in SampleKind.values) {
      final file = File('assets/replies/${kind.name}.json');
      final sample = jsonDecode(file.readAsStringSync()) as Map;
      for (final reply in sample['replies'] as List) {
        final source = File('../benchmark/replies/${(reply as Map)['source']}');
        final saved = jsonDecode(source.readAsStringSync()) as Map;
        expect(reply['chunks'], saved['chunks'], reason: source.path);
      }
    }
  });
}
