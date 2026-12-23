import 'package:structured_kit/structured_kit.dart';

import 'reply.dart';
import 'schemas.dart';

final _shapes = {
  for (final MapEntry(:key, :value) in schemas.entries)
    key: Shape.fromJsonSchema(value, decode: (json) => json),
};

/// Thrown when the kit wants to retry and no retry is saved.
final class RetryNeeded implements Exception {
  const RetryNeeded(this.message);

  /// What the kit would send to the model.
  final String message;
}

/// Runs the package on the saved reply [first], and on [retry] if it asks for
/// one. Null means that it found no valid value.
///
/// Without a [retry], throws a [RetryNeeded] when the kit asks for one. With
/// [maxRetries] 0 it never asks.
Future<Map<String, Object?>?> runKit(
  RecordedReply first, {
  RecordedReply? retry,
  int maxRetries = 1,
}) async {
  final kit = StructuredKit(_SavedModel(first, retry), maxRetries: maxRetries);
  try {
    final result = await kit.generate(
      _shapes[first.schemaName]!,
      prompt: _promptOf(first),
    );
    return result.value;
  } on StructuredOutputException {
    return null;
  }
}

/// The prompt inside the recorded message, before the schema was added.
String _promptOf(RecordedReply reply) => reply.message.substring(
  0,
  reply.message.lastIndexOf('\n\nReply with one JSON object'),
);

final class _SavedModel implements TextModel {
  _SavedModel(this._first, this._retry);

  final RecordedReply _first;
  final RecordedReply? _retry;
  var _requests = 0;

  @override
  bool get supportsSchema => _first.mode == Mode.schema;

  @override
  Stream<ModelChunk> generate(ModelRequest request) {
    final message = request.messages.single.text;
    final reply = _requests++ == 0 ? _first : _retry;
    if (reply == null) throw RetryNeeded(message);
    // Otherwise the saved replies would not represent the package.
    if (reply.message != message) {
      throw StateError('${reply.id} was recorded with another message.');
    }
    return Stream.fromIterable([
      for (final chunk in reply.chunks) TextChunk(chunk),
      FinishChunk(switch (reply.finishReason) {
        'stop' => FinishReason.complete,
        'length' => FinishReason.cutOff,
        _ => FinishReason.other,
      }),
    ]);
  }
}
