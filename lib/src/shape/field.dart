part of 'shape.dart';

/// Returns the value of one field while an object is being built.
typedef ReadField = F Function<F>(Field<F> field);

/// One named field of an object, whose value is a [T].
///
/// Keep each field in a variable. The same variable describes the field, reads
/// it when the object is built, and shows it while the reply streams.
final class Field<T> {
  Field._(this.name, this._shape, this.description, {bool required = true})
    : _required = required;

  /// Text of [minLength] to [maxLength] characters.
  ///
  /// With [allowed], only those exact texts pass.
  static Field<String> string(
    String name, {
    String? description,
    int? minLength,
    int? maxLength,
    List<String>? allowed,
  }) => Field._(
    name,
    Shape.string(minLength: minLength, maxLength: maxLength, allowed: allowed),
    description,
  );

  /// A whole number from [min] to [max]. `25.0` counts as 25.
  static Field<int> integer(
    String name, {
    String? description,
    int? min,
    int? max,
  }) => Field._(name, Shape.integer(min: min, max: max), description);

  /// Any number from [min] to [max].
  static Field<double> number(
    String name, {
    String? description,
    num? min,
    num? max,
  }) => Field._(name, Shape.number(min: min, max: max), description);

  /// `true` or `false`.
  static Field<bool> boolean(String name, {String? description}) =>
      Field._(name, Shape.boolean(), description);

  /// One of [values], written in JSON as its Dart name.
  static Field<E> enumeration<E extends Enum>(
    String name,
    List<E> values, {
    String? description,
  }) => Field._(name, Shape.enumeration(values), description);

  /// A list of [minItems] to [maxItems] values, each described by [items].
  static Field<List<T>> list<T>(
    String name,
    Shape<T> items, {
    String? description,
    int? minItems,
    int? maxItems,
  }) => Field._(
    name,
    Shape.list(items, minItems: minItems, maxItems: maxItems),
    description,
  );

  /// An object inside this one.
  static Field<T> object<T>(
    String name,
    ObjectShape<T> shape, {
    String? description,
  }) => Field._(name, shape, description);

  /// The key in the JSON object.
  final String name;

  /// What the field means, for the model to read.
  final String? description;

  final Shape<T> _shape;
  final bool _required;

  /// This field, but null when it is missing from the reply or is `null`.
  Field<T?> optional() => _required
      ? Field._(name, _NullableShape<T>(_shape), description, required: false)
      : this;

  Map<String, Object?> _toJsonSchema() => {
    ..._shape.toJsonSchema(),
    'description': ?description,
  };
}
