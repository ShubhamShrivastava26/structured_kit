import 'dart:convert';

import 'package:structured_kit/structured_kit.dart';
import 'package:structured_kit/testing.dart';
import 'package:test/test.dart';

const _request = ModelRequest([ModelMessage(MessageRole.user, 'Hi')]);

Future<String> _play(TextModel model) async => [
  await for (final chunk in model.generate(_request))
    switch (chunk) {
      TextChunk(:final text) => text,
      FinishChunk(:final reason) => '<${reason.name}>',
    },
].join('|');

final class _BrokenModel implements TextModel {
  @override
  bool get supportsSchema => true;

  @override
  Stream<ModelChunk> generate(ModelRequest request) async* {
    yield const TextChunk('a');
    throw const FormatException('lost');
  }
}

void main() {
  test('ReplayModel plays one reply for each request', () async {
    final model = ReplayModel(const [
      SavedReply(['a', 'b']),
      SavedReply(['c'], finishReason: FinishReason.cutOff),
    ], delay: const Duration(milliseconds: 1));
    expect(await _play(model), 'a|b|<complete>');
    expect(await _play(model), 'c|<cutOff>');
    expect(model.requests, [_request, _request]);
    expect(() => model.generate(_request), throwsStateError);
  });

  test('RecordingModel keeps replies that can be saved and played', () async {
    const reply = SavedReply(['a', 'b'], finishReason: FinishReason.refused);
    final model = RecordingModel(ReplayModel([reply], supportsSchema: true));
    expect(model.supportsSchema, isTrue);
    expect(await _play(model), 'a|b|<refused>');

    final json = jsonDecode(jsonEncode(model.replies.single));
    final loaded = SavedReply.fromJson(json as Map<String, Object?>);
    expect(await _play(ReplayModel([loaded])), 'a|b|<refused>');
  });

  test('RecordingModel does not keep a reply that broke off', () async {
    final model = RecordingModel(_BrokenModel());
    await expectLater(_play(model), throwsFormatException);
    await model.generate(_request).handleError((_) {}).drain<void>();
    expect(model.replies, isEmpty);
  });
}
