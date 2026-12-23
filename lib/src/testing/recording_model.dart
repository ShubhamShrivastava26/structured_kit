import 'dart:async';

import '../engine/text_model.dart';
import 'saved_reply.dart';

/// Passes requests to another model and keeps its replies, to save and play
/// later with a `ReplayModel`.
final class RecordingModel implements TextModel {
  /// Creates a model that records [model].
  RecordingModel(this.model);

  /// The model that is asked.
  final TextModel model;

  /// Every reply that ended without an error, in the order they ended.
  final List<SavedReply> replies = [];

  @override
  bool get supportsSchema => model.supportsSchema;

  @override
  Stream<ModelChunk> generate(ModelRequest request) {
    final chunks = <String>[];
    var finishReason = FinishReason.other;
    var failed = false;
    return model
        .generate(request)
        .map((chunk) {
          switch (chunk) {
            case TextChunk(:final text):
              chunks.add(text);
            case FinishChunk(:final reason):
              finishReason = reason;
          }
          return chunk;
        })
        .transform(
          StreamTransformer.fromHandlers(
            handleError: (error, trace, sink) {
              failed = true;
              sink.addError(error, trace);
            },
            handleDone: (sink) {
              if (!failed) {
                replies.add(SavedReply(chunks, finishReason: finishReason));
              }
              sink.close();
            },
          ),
        );
  }
}
