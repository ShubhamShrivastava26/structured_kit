# Streaming

`generate` waits for the whole reply. `stream` gives you the typed fields while
the model is still writing.

<img src="demo.gif" width="300" alt="A recipe card fills in, a reply with an unescaped quote is rejected, and the card fills in again from the retry.">

## The events

```dart
Future<void> showOrder(StructuredKit kit) async {
  final events = kit.stream(order, prompt: 'Two dosas for Asha, to Pune');
  await for (final event in events) {
    switch (event) {
      case Filling(:final fields):
        print('${fields.peek(customer)} (${fields.statusOf(customer).name})');
      case Retrying(:final issues):
        print('Trying again: $issues');
      case Done(:final result):
        print('Order for ${result.value.customer}');
      case Failed(:final error):
        print('No order: ${error.attempts.last.issues}');
    }
  }
}
```

| Event | When | What it holds |
| --- | --- | --- |
| `Filling` | More text arrived | `fields`, the raw `text`, `repairs` so far |
| `Retrying` | The reply was rejected, and the model is asked again | `issues` |
| `Done` | A reply passed every check. Always the last event | `result` |
| `Failed` | No reply passed. Always the last event | `error` |

```mermaid
stateDiagram-v2
    [*] --> Filling
    Filling --> Filling: more text
    Filling --> Done: passed
    Filling --> Retrying: rejected, tries left
    Filling --> Failed: rejected, no tries left
    Retrying --> Filling: fields start empty
    Done --> [*]
    Failed --> [*]
```

After `Retrying`, the fields start empty again, because the new reply may be
completely different.

A lost connection is not an event. It arrives as an error of the stream. See
[Errors and retries](errors-and-retries.md).

## Reading a field

`fields.peek(field)` gives its value so far, or null. `fields.statusOf(field)`
says how much has arrived.

| Type | While it is arriving | When it is complete |
| --- | --- | --- |
| Text | Grows | The whole text |
| Number, boolean, enum | null | The value |
| List | Its finished items, and the text being written | The whole list |
| Object | null. Use `fields.object` | The built value |

A complete value that breaks a rule gives null, so nothing wrong is shown as
finished.

**Fields finish slightly late.** In `{"minutes": 2`, the 2 could still become 25.
Text can also be followed by a stray quote. So a field counts as complete only
when what comes next proves it, which is usually the next key.

`fields` is a snapshot. It does not change later, so it is safe to keep in your
app's state.

## Nested objects and lists

`fields.object` gives a partial view of one object. `fields.items` gives one view
for each object in a list, and the last may still be arriving:

```dart
void showNested(PartialFields fields) {
  final address = fields.object(deliverTo);
  print('City: ${address.peek(city) ?? 'not yet'}');

  for (final item in fields.items(items)) {
    print('${item.peek(itemCount) ?? '?'} x ${item.peek(itemName) ?? '...'}');
  }
}
```

## Optional fields

For an optional field, null can mean that it has not arrived or that there is
none. The status tells you which:

```dart
String noteLine(PartialFields fields) {
  final text = fields.peek(note);
  return switch (fields.statusOf(note)) {
    FieldStatus.waiting => 'Note: waiting',
    FieldStatus.streaming => 'Note: $text',
    FieldStatus.complete => text == null ? 'No note' : 'Note: $text',
  };
}
```

If the model leaves the field out, its status stays `waiting`. When `Done`
arrives, use `result.value`.

## Stopping

Cancelling the subscription stops the request, also before the first text
arrives:

```dart
class OrderScreen {
  OrderScreen(this.kit);

  final StructuredKit kit;
  StreamSubscription<StructuredEvent<Order>>? _events;

  void start(String prompt) {
    _events?.cancel();
    _events = kit
        .stream(order, prompt: prompt)
        .listen(show, onError: (Object error) => print('No reply: $error'));
  }

  Future<void> stop() async => _events?.cancel();

  void show(StructuredEvent<Order> event) => print(event);
}
```

Leaving an `await for` loop early, with `break` or `return`, cancels it too.
`generate` cannot be cancelled, so use `stream` for anything a user may leave.

The model is asked when you start listening. Each stream can be listened to once.
