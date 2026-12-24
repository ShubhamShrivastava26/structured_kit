// The code in doc/describing-data.md. guides_test.dart checks that they match.

import 'package:structured_kit/structured_kit.dart';

enum Priority { low, normal, high }

class Address {
  Address({required this.street, required this.city});

  final String street;
  final String city;
}

class OrderItem {
  OrderItem({required this.name, required this.count});

  final String name;
  final int count;
}

class Order {
  Order({
    required this.customer,
    required this.priority,
    required this.address,
    required this.items,
    this.note,
  });

  final String customer;
  final Priority priority;
  final Address address;
  final List<OrderItem> items;
  final String? note;
}

// Address

final street = Field.string('street');
final city = Field.string('city');
final address = Shape.object(
  fields: [street, city],
  build: (read) => Address(street: read(street), city: read(city)),
);

// Item

final itemName = Field.string('name', description: 'As written on the label');
final itemCount = Field.integer('count', min: 1, max: 99);
final orderItem = Shape.object(
  fields: [itemName, itemCount],
  build: (read) => OrderItem(name: read(itemName), count: read(itemCount)),
);

// Order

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

// Allowed text

final currency = Field.string('currency', allowed: ['EUR', 'INR', 'USD']);

// Check

final from = Field.integer('from', min: 0);
final to = Field.integer('to', min: 0);
final range = Shape.object(
  fields: [from, to],
  build: (read) => (from: read(from), to: read(to)),
  check: (range) => range.to < range.from ? '"to" is below "from"' : null,
);

// Convert

final day = Field.string('day', description: 'As YYYY-MM-DD');
final visit = Shape.object(
  fields: [day],
  build: (read) => DateTime.parse(read(day)),
);

// Existing schema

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

final ageField = Field.integer('age').optional();
