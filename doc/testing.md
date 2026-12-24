# Testing

`package:structured_kit/testing.dart` lets you test your app without a model, a
network or a key. The tests are fast and give the same result every time.

The examples use the `address` and `orderItem` shapes from
[Describing your data](describing-data.md).

## Play a reply

A `ReplayModel` plays saved replies, one for each request. A `SavedReply` is a list
of pieces, because a real model sends text in pieces:

```dart
test('reads an address', () async {
  final model = ReplayModel([
    SavedReply(['{"street":"MG Road ', '12","city":"Pune"}']),
  ]);
  final result = await StructuredKit(model).generate(address, prompt: 'Hi');
  expect(result.value.city, 'Pune');
});
```

## Test a retry

Give it a bad reply, then a good one. `model.requests` has what was sent:

```dart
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
```

If your code asks more often than there are replies, the `ReplayModel` ends the
stream with a `StateError`.

## Test a failure

Set why the model stopped:

```dart
test('reports a reply that was cut off', () async {
  final model = ReplayModel([
    SavedReply(['{"street":"MG R'], finishReason: FinishReason.cutOff),
  ]);
  await expectLater(
    StructuredKit(model).generate(address, prompt: 'Hi'),
    throwsA(isA<StructuredOutputException>()),
  );
});
```

`FinishReason.refused` tests a refusal the same way.

## Test streaming

Each piece of text gives one `Filling` event:

```dart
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
```

To see it move in a real app, add `delay: Duration(milliseconds: 50)` to the
`ReplayModel`. The example app works like this.

## Test only a shape

`parse` needs no model at all:

```dart
test('rejects a count of zero', () {
  final result = orderItem.parse('{"name":"Dosa","count":0}');
  expect(
    (result as Rejected).issues.single.message,
    'expected at least 1, got 0',
  );
});
```

## Record real replies

Written replies are tidier than real ones. Wrap your real model once, save what it
says, and play that in your tests:

```dart
Future<String> record(TextModel realModel) async {
  final model = RecordingModel(realModel);
  await StructuredKit(model).generate(address, prompt: 'An address in Pune');
  return jsonEncode(model.replies);
}
```

```dart
List<SavedReply> load(String json) => [
  for (final reply in jsonDecode(json) as List<Object?>)
    SavedReply.fromJson(reply! as Map<String, Object?>),
];
```

A reply that ended with an error, or was cancelled, is not recorded. Replies may
repeat what was in the prompt, so do not record private data. Check that the model's
licence lets you publish its replies.

## What this does not test

A `ReplayModel` shows that your app handles the replies you gave it. It says nothing
about how often a real model gets the answer right. For that, collect prompts with
known answers and score them, as the [benchmark](../benchmark) does.
