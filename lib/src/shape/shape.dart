import 'dart:convert';

import '../issue.dart';
import '../parse/json_node.dart';
import '../parse/json_parser.dart';
import '../parse/path.dart';
import 'parse_result.dart';

part 'field.dart';
part 'json_schema.dart';
part 'object_shape.dart';
part 'partial_fields.dart';
part 'value_shapes.dart';

/// Describes a value: its JSON Schema, its checks and its Dart type.
///
/// Start with [Shape.object]. The other shapes describe the items of a
/// [Field.list].
sealed class Shape<T> {
  const Shape._();

  /// Text of [minLength] to [maxLength] characters.
  ///
  /// With [allowed], only those exact texts pass.
  static Shape<String> string({
    int? minLength,
    int? maxLength,
    List<String>? allowed,
  }) => _StringShape(minLength, maxLength, allowed);

  /// A whole number from [min] to [max]. `25.0` counts as 25.
  static Shape<int> integer({int? min, int? max}) => _IntegerShape(min, max);

  /// Any number from [min] to [max].
  static Shape<double> number({num? min, num? max}) => _NumberShape(min, max);

  /// `true` or `false`.
  static Shape<bool> boolean() => const _BooleanShape();

  /// One of [values], written in JSON as its Dart name.
  static Shape<E> enumeration<E extends Enum>(List<E> values) =>
      _EnumShape(values);

  /// A list of [minItems] to [maxItems] values, each described by [items].
  static Shape<List<T>> list<T>(
    Shape<T> items, {
    int? minItems,
    int? maxItems,
  }) => _ListShape(items, minItems, maxItems);

  /// An object with [fields], turned into a [T] by [build].
  ///
  /// [build] gets a function that returns the value of any of the [fields].
  /// If it throws, for example because a date is invalid, the error becomes an
  /// issue. [check] can return a problem with the finished value, or null if
  /// all is well.
  ///
  /// A reply with a field that is not listed is rejected.
  static ObjectShape<T> object<T>({
    required List<Field<Object?>> fields,
    required T Function(ReadField read) build,
    String? Function(T value)? check,
  }) => ObjectShape._typed(fields, build, check);

  /// An object described by a JSON [schema], turned into a [T] by [decode].
  ///
  /// [decode] is usually a `fromJson` constructor. If it throws, the error
  /// becomes an issue.
  ///
  /// Throws an [ArgumentError] if the schema uses a keyword that is not
  /// supported, so that no rule is ignored silently. These are supported:
  ///
  /// - `type`, alone or with `null`, as in `['string', 'null']`
  /// - `properties`, `required`, and `additionalProperties` as true or false
  /// - `items`, `minItems` and `maxItems`
  /// - `minLength` and `maxLength`, and `enum` for strings
  /// - `minimum` and `maximum`
  /// - `title`, `description`, `default`, `examples`, `$schema`, `$id` and
  ///   `$comment`, which are sent to the model but check nothing
  static ObjectShape<T> fromJsonSchema<T>(
    Map<String, Object?> schema, {
    required T Function(Map<String, dynamic> json) decode,
  }) {
    // A copy, so that later changes to the map cannot affect the shape.
    final copy = jsonDecode(jsonEncode(schema)) as Map<String, Object?>;
    return _objectFromSchema(copy, r'$', decode);
  }

  /// This shape as a JSON Schema.
  Map<String, Object?> toJsonSchema();

  /// The value of [node], or null after adding to [issues].
  ///
  /// If the reply broke off inside [node], only its finished parts are checked
  /// and the answer is null.
  T? _read(JsonNode node, String path, List<Issue> issues);

  /// The value of [node] if it can be shown already.
  T? _peek(JsonNode node) {
    if (!node.complete) return null;
    final issues = <Issue>[];
    final value = _read(node, r'$', issues);
    return issues.isEmpty ? value : null;
  }

  /// A copy of [node] that will not change as more of the reply arrives.
  ///
  /// Follows the shape and not the reply, so a deeply nested reply is safe.
  JsonNode _freeze(JsonNode node) => node.complete ? node : LiteralNode();
}

/// Reads the reply in [parser], which must be closed.
ParseResult<T> readReply<T>(ObjectShape<T> shape, JsonParser parser) {
  final root = parser.root;
  final stopped = parser.issue;
  final issues = <Issue>[];
  // With a second object in the reply, it is unclear which one to check.
  final value = root == null || stopped != null && root.complete
      ? null
      : shape._read(root, r'$', issues);
  if (stopped != null) issues.add(stopped);
  return issues.isEmpty
      ? Accepted(value as T, repairs: parser.repairs)
      : Rejected(issues, repairs: parser.repairs);
}

/// The fields of [root] as they are now.
PartialFields freezeFields(ObjectShape<Object?> shape, ObjectNode? root) =>
    PartialFields._(shape, root == null ? null : shape._freeze(root));
