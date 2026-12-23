/// A value in the reply, which may still be arriving.
sealed class JsonNode {
  /// The value so far, as `jsonDecode` would give it.
  Object? get value;

  /// Whether the value has ended and will not change.
  bool complete = false;
}

/// An object. Fields appear as soon as their value starts.
final class ObjectNode extends JsonNode {
  /// The fields so far, in the order they arrived.
  final Map<String, JsonNode> fields = {};

  /// Holds completed values, and objects and lists that are still filling.
  @override
  final Map<String, Object?> value = {};
}

/// A list. Items appear as soon as they start.
final class ListNode extends JsonNode {
  /// The items so far.
  final List<JsonNode> items = [];

  /// Holds completed values, and objects and lists that are still filling.
  @override
  final List<Object?> value = [];
}

/// A string.
final class StringNode extends JsonNode {
  /// Receives the text as it arrives.
  final StringBuffer buffer = StringBuffer();

  @override
  String get value {
    final text = buffer.toString();
    if (complete || text.isEmpty) return text;
    // An emoji is two code units. Wait for the second one.
    final last = text.codeUnitAt(text.length - 1);
    final half = last >= 0xD800 && last <= 0xDBFF;
    return half ? text.substring(0, text.length - 1) : text;
  }
}

/// A number, `true`, `false` or `null`. The value means nothing until
/// [complete], because `12` may become `120`.
final class LiteralNode extends JsonNode {
  @override
  Object? value;
}
