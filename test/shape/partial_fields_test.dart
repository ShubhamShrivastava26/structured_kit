import 'package:structured_kit/src/parse/json_parser.dart';
import 'package:structured_kit/src/shape/shape.dart';
import 'package:test/test.dart';

import 'recipe.dart';

PartialFields _after(ObjectShape<Object?> shape, String text) =>
    freezeFields(shape, (JsonParser()..add(text)).root);

final _name = Field.string('name');
final _price = Field.number('price');
final _items = Field.list(
  'items',
  Shape.object(fields: [_name, _price], build: (r) => (r(_name), r(_price))),
);
final _order = Shape.object(fields: [_items], build: (read) => read(_items));

void main() {
  test('peek has the type of the field', () {
    final fields = _after(recipeShape, '{"title": "Dal"');
    final String? name = fields.peek(title);
    final int? time = fields.peek(minutes);
    final List<String>? list = fields.peek(steps);
    expect((name, time, list), ('Dal', null, null));
  });

  test('everything waits before the object starts', () {
    final fields = _after(recipeShape, 'Here it is:');
    expect(fields.peek(title), isNull);
    expect(fields.statusOf(title), FieldStatus.waiting);
  });

  test('text grows, then completes', () {
    (String?, FieldStatus) at(String text) {
      final fields = _after(recipeShape, text);
      return (fields.peek(title), fields.statusOf(title));
    }

    expect(at('{"title": '), (null, FieldStatus.waiting));
    expect(at('{"title": "Da'), ('Da', FieldStatus.streaming));
    expect(at('{"title": "Dal"'), ('Dal', FieldStatus.streaming));
    expect(at('{"title": "Dal", "'), ('Dal', FieldStatus.complete));
  });

  test('numbers and enums appear only once complete', () {
    expect(_after(recipeShape, '{"minutes": 12').peek(minutes), isNull);
    expect(_after(recipeShape, '{"minutes": 120, "').peek(minutes), 120);
    final partly = _after(recipeShape, '{"level": "hard"');
    expect(partly.peek(level), isNull);
    expect(partly.statusOf(level), FieldStatus.streaming);
    expect(_after(recipeShape, '{"level": "hard", "').peek(level), Level.hard);
  });

  test('text with allowed values appears only once complete', () {
    final field = Field.string('x', allowed: ['on', 'one']);
    final shape = Shape.object(fields: [field], build: (read) => read(field));
    expect(_after(shape, '{"x": "on').peek(field), isNull);
    expect(_after(shape, '{"x": "one"}').peek(field), 'one');
  });

  test('a complete value that breaks a rule is not shown', () {
    final fields = _after(recipeShape, '{"minutes": 0, "level": "no", "');
    expect(fields.peek(minutes), isNull);
    expect(fields.statusOf(minutes), FieldStatus.complete);
    expect(fields.peek(level), isNull);
  });

  test('a list shows finished items and the text being written', () {
    List<String>? at(String text) => _after(recipeShape, text).peek(steps);
    expect(at('{"steps": ['), isEmpty);
    expect(at('{"steps": ["Rinse", "Bo'), ['Rinse', 'Bo']);
    expect(at('{"steps": ["Rinse", "Boil"]'), ['Rinse', 'Boil']);
  });

  test('an optional field works like any other', () {
    expect(_after(recipeShape, '{"note": "Se').peek(note), 'Se');
    final none = _after(recipeShape, '{"note": null}');
    expect(none.peek(note), isNull);
    expect(none.statusOf(note), FieldStatus.complete);
  });

  test('items gives a partial view of each object', () {
    final fields = _after(
      _order,
      '{"items": [{"name": "Tea", "price": 2}, {"name": "Cof',
    );
    expect(fields.peek(_items), [('Tea', 2.0)]);
    final [first, second] = fields.items(_items);
    expect((first.peek(_name), first.peek(_price)), ('Tea', 2.0));
    expect((second.peek(_name), second.peek(_price)), ('Cof', null));
    expect(second.statusOf(_price), FieldStatus.waiting);
  });

  test('items is empty before the list and works when it is optional', () {
    final field = _items.optional();
    final shape = Shape.object(fields: [field], build: (read) => read(field));
    expect(_after(shape, '{').items(field), isEmpty);
    expect(_after(shape, '{"items": [{').items(field), hasLength(1));
  });

  test('items keeps its place for an item that is not an object', () {
    final [first, second] = _after(_order, '{"items": [7, {}]}').items(_items);
    expect(first.peek(_name), isNull);
    expect(second.statusOf(_name), FieldStatus.waiting);
  });

  group('object', () {
    final city = Field.string('city');
    final seats = Field.integer('seats');
    final venue = Field.object(
      'venue',
      Shape.object(
        fields: [city, seats],
        build: (read) => (read(city), read(seats)),
      ),
    );
    final event = Shape.object(fields: [venue], build: (read) => read(venue));

    test('fills in before it is complete', () {
      final fields = _after(event, '{"venue": {"city": "Pune", "seats": 4');
      expect(fields.peek(venue), isNull);
      expect(fields.statusOf(venue), FieldStatus.streaming);
      final inner = fields.object(venue);
      expect(inner.peek(city), 'Pune');
      expect(inner.statusOf(city), FieldStatus.complete);
      expect(inner.peek(seats), isNull);

      final whole = _after(event, '{"venue": {"city": "Pune", "seats": 40}}');
      expect(whole.object(venue).peek(seats), 40);
      expect(whole.peek(venue), ('Pune', 40));
    });

    test('waits before it starts, or if something else came', () {
      for (final reply in ['', '{', '{"venue": ', '{"venue": 7}']) {
        final inner = _after(event, reply).object(venue);
        expect(inner.peek(city), isNull, reason: reply);
        expect(inner.statusOf(city), FieldStatus.waiting, reason: reply);
      }
    });

    test('works when it is optional', () {
      final field = venue.optional();
      final shape = Shape.object(fields: [field], build: (read) => read(field));
      final some = _after(shape, '{"venue": {"city": "Pu');
      expect(some.object(field).peek(city), 'Pu');
      final none = _after(shape, '{"venue": null}');
      expect(none.object(field).peek(city), isNull);
      expect(none.statusOf(field), FieldStatus.complete);
    });

    test('is a snapshot too', () {
      final parser = JsonParser()..add('{"venue": {"city": "Pu');
      final before = freezeFields(event, parser.root).object(venue);
      parser.add('ne", "seats": 40}}');
      expect(before.peek(city), 'Pu');
      expect(before.statusOf(seats), FieldStatus.waiting);
    });
  });

  test('asking for the wrong field is a mistake in the app', () {
    final fields = _after(recipeShape, '{');
    expect(() => fields.peek(_name), throwsArgumentError);
    expect(() => fields.statusOf(_name), throwsArgumentError);
    expect(() => fields.items(steps), throwsArgumentError);
    expect(() => fields.object(title), throwsArgumentError);
    expect(() => fields.object(steps), throwsArgumentError);
  });

  test('a schema shape is read with a field of the same name', () {
    final shape = Shape.fromJsonSchema({
      'type': 'object',
      'properties': {
        'title': {'type': 'string'},
      },
    }, decode: (json) => json);
    expect(_after(shape, '{"title": "Da').peek(title), 'Da');
  });

  test('a snapshot does not change as more arrives', () {
    final parser = JsonParser()..add('{"items": [{"name": "Te');
    final before = freezeFields(_order, parser.root);
    parser
      ..add('a", "price": 2}, {"name": "Coffee", "price": 3}]}')
      ..close();
    expect(before.items(_items).single.peek(_name), 'Te');
    expect(before.statusOf(_items), FieldStatus.streaming);
    expect(freezeFields(_order, parser.root).peek(_items), hasLength(2));
  });

  test('a very deep reply is safe', () {
    final deep = '{"title": ${'[' * 100000}';
    expect(_after(recipeShape, deep).peek(title), isNull);
    expect(recipeShape.parse(deep), isA<Object>());
  });

  test('a value once complete never changes', () {
    const reply =
        '{"title": "Dal", "minutes": 25, "level": "easy", '
        '"steps": ["Rinse", "Boil"], "note": "Hot"}';
    final parser = JsonParser();
    final settled = <Field<Object?>, String>{};
    for (final char in reply.split('')) {
      parser.add(char);
      final fields = freezeFields(recipeShape, parser.root);
      for (final field in [title, minutes, level, steps, note]) {
        if (fields.statusOf(field) != FieldStatus.complete) continue;
        final value = '${fields.peek(field)}';
        expect(settled.putIfAbsent(field, () => value), value);
      }
    }
    expect(settled, hasLength(5));
  });
}
