// The code in doc/testing.md. guides_test.dart checks that they match.

import 'dart:convert';

import 'package:structured_kit/structured_kit.dart';
import 'package:structured_kit/testing.dart';
import 'package:test/test.dart';

import 'describing_data.dart';

void main() {
  // One reply

  test('reads an address', () async {
    final model = ReplayModel([
      SavedReply(['{"street":"MG Road ', '12","city":"Pune"}']),
    ]);
    final result = await StructuredKit(model).generate(address, prompt: 'Hi');
    expect(result.value.city, 'Pune');
  });

  // Retry

  test('asks again when the city is missing', () async {
    final model = ReplayModel([
      SavedReply(['{"street":"MG Road 12"}']),
      SavedReply(['{"street":"MG Road 12","city":"Pune"}']),
    ]);
    final result = await StructuredKit(model).generate(address, prompt: 'Hi');
    expect(result.attempts, 2);
    expect(
      model.requests.last.messages.single.text,
      contains(r'$.city: missing required field'),
    );
  });

  // Cut off

  test('reports a reply that was cut off', () async {
    final model = ReplayModel([
      SavedReply(['{"street":"MG R'], finishReason: FinishReason.cutOff),
    ]);
    await expectLater(
      StructuredKit(model).generate(address, prompt: 'Hi'),
      throwsA(isA<StructuredOutputException>()),
    );
  });

  // Streaming

  test('shows the street while it arrives', () async {
    final model = ReplayModel([
      SavedReply(['{"street":"MG', ' Road 12","city":"Pune"}']),
    ]);
    final streets = [
      await for (final event in StructuredKit(
        model,
      ).stream(address, prompt: 'Hi'))
        if (event case Filling(:final fields)) fields.peek(street),
    ];
    expect(streets, ['MG', 'MG Road 12']);
  });

  // Shape only

  test('rejects a count of zero', () {
    final result = orderItem.parse('{"name":"Dosa","count":0}');
    expect(
      (result as Rejected).issues.single.message,
      'expected at least 1, got 0',
    );
  });

  test('a recorded reply can be played again', () async {
    final real = ReplayModel([
      SavedReply(['{"street":"MG Road 12","city":"Pune"}']),
    ]);
    final json = await record(real);
    final result = await StructuredKit(
      ReplayModel(load(json)),
    ).generate(address, prompt: 'Hi');
    expect(result.value.city, 'Pune');
  });
}

// Record

Future<String> record(TextModel realModel) async {
  final model = RecordingModel(realModel);
  await StructuredKit(model).generate(address, prompt: 'An address in Pune');
  return jsonEncode(model.replies);
}

List<SavedReply> load(String json) => [
  for (final reply in jsonDecode(json) as List<Object?>)
    SavedReply.fromJson(reply! as Map<String, Object?>),
];
