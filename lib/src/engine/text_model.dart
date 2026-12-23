/// Any model that turns a request into text.
///
/// Implement this to connect a model that the package does not know, such as
/// one that runs on the device.
abstract interface class TextModel {
  /// Whether the model can be made to follow [ModelRequest.schema].
  bool get supportsSchema;

  /// Sends [request] and gives the reply as it arrives.
  ///
  /// Errors in the stream, such as a lost connection, reach the app unchanged.
  /// Cancelling the stream should stop the request.
  Stream<ModelChunk> generate(ModelRequest request);
}

/// What to ask a model.
final class ModelRequest {
  /// Creates a request.
  const ModelRequest(this.messages, {this.schema, this.maxOutputTokens});

  /// The conversation, oldest message first.
  final List<ModelMessage> messages;

  /// The JSON Schema that the model must be made to follow, or null if the
  /// prompt alone asks for it.
  final Map<String, Object?>? schema;

  /// The most tokens the reply may have, or null for the model's own limit.
  final int? maxOutputTokens;
}

/// One message to a model.
final class ModelMessage {
  /// Creates a message from [role].
  const ModelMessage(this.role, this.text);

  /// Who the message is from.
  final MessageRole role;

  /// What the message says.
  final String text;
}

/// Who a [ModelMessage] is from.
enum MessageRole {
  /// Standing instructions from the app.
  system,

  /// The person, or the app asking for them.
  user,

  /// The model.
  assistant,
}

/// A piece of a model's reply: [TextChunk] or [FinishChunk].
sealed class ModelChunk {
  const ModelChunk();
}

/// Some more text.
final class TextChunk extends ModelChunk {
  /// Creates a chunk with [text].
  const TextChunk(this.text);

  /// The text, which may break off anywhere.
  final String text;
}

/// Says why the model stopped. It comes after all the text.
final class FinishChunk extends ModelChunk {
  /// Creates a chunk with [reason].
  const FinishChunk(this.reason);

  /// Why the model stopped.
  final FinishReason reason;
}

/// Why a model stopped writing.
enum FinishReason {
  /// It had finished.
  complete,

  /// It reached the token limit.
  cutOff,

  /// It, or its provider, refused to answer.
  refused,

  /// Something else, or it did not say.
  other,
}
