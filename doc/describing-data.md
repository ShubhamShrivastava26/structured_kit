# Describing your data

A **field** is one named value. A **shape** is a set of fields and a function
that builds your type from them. There is no code generation.

Keep each field in a variable. You use the same variable to describe the value,
to read it, and to [show it while it arrives](streaming.md).

## Field types

| Field | Dart type | Rules you can add |
| --- | --- | --- |
| `Field.string` | `String` | `minLength`, `maxLength`, `allowed` |
| `Field.integer` | `int` | `min`, `max` |
| `Field.number` | `double` | `min`, `max` |
| `Field.boolean` | `bool` | |
| `Field.enumeration` | Your enum | |
| `Field.list` | `List` of anything here | `minItems`, `maxItems` |
| `Field.object` | Your class | The rules of its shape |

Every field takes a `description`. The model reads it, so use it to say what a
name cannot, such as a unit or a format.

## A complete example

An order has a customer, a priority, one address, a list of items and perhaps a
note. Start with the smallest parts. Here is the address:

```dart
final street = Field.string('street');
final city = Field.string('city');
final address = Shape.object(
  fields: [street, city],
  build: (read) => Address(street: read(street), city: read(city)),
);
```

Each item in the list:

```dart
final itemName = Field.string('name', description: 'As written on the label');
final itemCount = Field.integer('count', min: 1, max: 99);
final orderItem = Shape.object(
  fields: [itemName, itemCount],
  build: (read) => OrderItem(name: read(itemName), count: read(itemCount)),
);
```

And the order, which uses both:

```dart
final customer = Field.string('customer');
final priority = Field.enumeration('priority', Priority.values);
final deliverTo = Field.object('address', address);
final items = Field.list('items', orderItem, minItems: 1);
final note = Field.string('note', maxLength: 200).optional();
final order = Shape.object(
  fields: [customer, priority, deliverTo, items, note],
  build: (read) => Order(
    customer: read(customer),
    priority: read(priority),
    address: read(deliverTo),
    items: read(items),
    note: read(note),
  ),
);
```

`read` returns the right type for each field, so `read(itemCount)` is an `int`
and `read(note)` is a `String?`. Reading a field that is not in `fields` throws an
`ArgumentError`, because that is a mistake in the app.

## Optional fields

`.optional()` gives null when the field is missing or is `null`. Every other
field is required. A required field that is missing rejects the reply.

If your data may really lack a value, make the field optional. Otherwise the
model has to invent something.

## Text from a fixed set

Use an enum when you have one. For other text, list what is allowed:

```dart
final currency = Field.string('currency', allowed: ['EUR', 'INR', 'USD']);
```

## Rules across fields

`check` gets the finished value. Return a problem, or null if all is well:

```dart
final from = Field.integer('from', min: 0);
final to = Field.integer('to', min: 0);
final range = Shape.object(
  fields: [from, to],
  build: (read) => (from: read(from), to: read(to)),
  check: (range) => range.to < range.from ? '"to" is below "from"' : null,
);
```

A `"to"` that is too low gives this issue, which is also sent to the model in the
retry:

```text
$: "to" is below "from"
```

## Converting values

You can convert inside `build`. If that throws, the error becomes an issue and
the model is asked again:

```dart
final day = Field.string('day', description: 'As YYYY-MM-DD');
final visit = Shape.object(
  fields: [day],
  build: (read) => DateTime.parse(read(day)),
);
```

```text
$: could not build the value: FormatException: Invalid date format next week
```

Do not start other work inside `build`, because it may run for a reply that is
then rejected.

## The JSON Schema

You rarely need it, but `orderItem.toJsonSchema()` gives this:

```json
{
  "type": "object",
  "properties": {
    "name": {"type": "string", "description": "As written on the label"},
    "count": {"type": "integer", "minimum": 1, "maximum": 99}
  },
  "required": ["name", "count"],
  "additionalProperties": false
}
```

## Using a schema you already have

If you have a JSON Schema and a `fromJson`, use them as they are:

```dart
class Person {
  Person.fromJson(Map<String, dynamic> json)
    : name = json['name'] as String,
      age = json['age'] as int?;

  final String name;
  final int? age;
}

final person = Shape.fromJsonSchema({
  'type': 'object',
  'properties': {
    'name': {'type': 'string'},
    'age': {
      'type': ['integer', 'null'],
      'minimum': 0,
    },
  },
  'required': ['name'],
  'additionalProperties': false,
}, decode: Person.fromJson);
```

To show one of its fields while streaming, describe that field once more with the
same name:

```dart
final ageField = Field.integer('age').optional();
```

These keywords are supported:

- `type`, alone or with `null`
- `properties`, `required`, and `additionalProperties` as true or false
- `items`, `minItems` and `maxItems`
- `minLength` and `maxLength`, and `enum` for strings
- `minimum` and `maximum`
- `title`, `description`, `default`, `examples`, `$schema`, `$id` and `$comment`,
  which the model sees but which check nothing

Anything else, such as `$ref`, `anyOf` or `pattern`, throws an `ArgumentError`
when you create the shape. That way no rule is ignored without you knowing.

## Good to know

- **Types are strict.** `"2"` is not accepted for a number:

  ```text
  $.count: expected integer, got "2"
  ```

- **A field you did not list is rejected**, because it usually means that the
  model misunderstood:

  ```text
  $.size: unexpected field
  ```

  A shape made from a JSON Schema follows its `additionalProperties` instead.
- **The top level must be an object.** To get a list, put it in a field.
- `25.0` counts as the integer 25.
- Length counts whole characters, so most emoji count once.
- **Keep shapes small.** Every field adds to the prompt, and small models lose
  track of large schemas.
