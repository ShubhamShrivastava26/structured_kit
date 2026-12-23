import '../engine/text_model.dart';

/// A model's reply, in the pieces it arrived in.
final class SavedReply {
  /// Creates a reply from its [chunks].
  const SavedReply(this.chunks, {this.finishReason = FinishReason.complete});

  /// Reads what [toJson] wrote.
  factory SavedReply.fromJson(Map<String, Object?> json) => SavedReply(
    (json['chunks']! as List<Object?>).cast<String>(),
    finishReason: FinishReason.values.byName(json['finishReason']! as String),
  );

  /// The pieces of text, in order.
  final List<String> chunks;

  /// Why the model stopped.
  final FinishReason finishReason;

  /// This reply as JSON, to keep in a file.
  Map<String, Object?> toJson() => {
    'finishReason': finishReason.name,
    'chunks': chunks,
  };
}
