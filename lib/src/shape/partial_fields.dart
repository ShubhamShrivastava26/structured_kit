part of 'shape.dart';

/// How much of a field has arrived.
enum FieldStatus {
  /// Nothing to show yet. A number stays here until its last digit is certain.
  waiting,

  /// The value has started and is not finished.
  streaming,

  /// The value is finished and will not change in this attempt.
  complete,
}

/// The typed fields of an object that is still arriving.
///
/// It is a snapshot: it does not change when more of the reply arrives.
final class PartialFields {
  PartialFields._(this._shape, JsonNode? node)
    : _node = node is ObjectNode ? node : null;

  final ObjectShape<Object?> _shape;

  /// Null if the object has not started, or something else came instead.
  final ObjectNode? _node;

  JsonNode? _find(Field<Object?> field) =>
      _node?.fields[_shape._declared(field).name];

  /// The value of [field] so far, or null if there is nothing to show.
  ///
  /// Text grows as it arrives. A list shows its finished items and the text
  /// being written. Everything else appears once it is complete.
  ///
  /// A complete value that breaks a rule of the shape gives null, so nothing
  /// wrong is shown as finished.
  T? peek<T>(Field<T> field) {
    final node = _find(field);
    return node == null ? null : field._shape._peek(node);
  }

  /// How much of [field] has arrived.
  FieldStatus statusOf(Field<Object?> field) => switch (_find(field)) {
    null => FieldStatus.waiting,
    JsonNode(complete: true) => FieldStatus.complete,
    _ => FieldStatus.streaming,
  };

  /// A partial view of the object in [field]. Its fields wait until it starts.
  ///
  /// Throws an [ArgumentError] if the field does not hold an object.
  PartialFields object(Field<Object?> field) {
    final node = _find(field);
    final shape = _withoutNull(field._shape);
    if (shape is! ObjectShape<Object?>) {
      throw ArgumentError.value(field.name, 'field', 'is not an object');
    }
    return PartialFields._(shape, node);
  }

  /// A partial view of each object in the list [field], the last of which may
  /// still be arriving.
  ///
  /// Throws an [ArgumentError] if the list does not hold objects.
  List<PartialFields> items(Field<List<Object?>?> field) {
    final node = _find(field);
    final shape = _withoutNull(field._shape);
    final items = shape is _ListShape<Object?> ? shape._items : null;
    if (items is! ObjectShape<Object?>) {
      throw ArgumentError.value(
        field.name,
        'field',
        'is not a list of objects',
      );
    }
    return [
      if (node is ListNode)
        for (final item in node.items) PartialFields._(items, item),
    ];
  }

  static Shape<Object?> _withoutNull(Shape<Object?> shape) =>
      shape is _NullableShape<Object?> ? shape._inner : shape;
}
