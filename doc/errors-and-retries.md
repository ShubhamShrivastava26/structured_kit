# Errors and retries

Two kinds of things go wrong, and they are kept apart:

- **The model answered, but the reply is not usable.** The kit asks again, and
  gives up with a `StructuredOutputException`.
- **There was no proper answer**, such as a lost connection. The error reaches
  you unchanged, and the kit does not retry.

| What happened | Retried by the kit | `generate` throws | `stream` gives |
| --- | --- | --- | --- |
| Broken JSON, a wrong type or a missing field | Yes, once by default | `StructuredOutputException` | `Failed` |
| Cut off by the token limit | No | `StructuredOutputException` | `Failed` |
| The model refused | No | `StructuredOutputException` | `Failed` |
| The service answered with an error | No | `ModelApiException` | An error |
| No connection | No | `http.ClientException` | An error |
| A mistake in the app, such as reading an undeclared field | No | `ArgumentError` | An error |

A refusal or a cut-off reply is not retried, because asking again would most
likely end the same way. If the whole object had arrived before the cut, it is
accepted.

## Handling all of them

```dart
Future<String> takeOrder(StructuredKit kit, String prompt) async {
  try {
    final result = await kit.generate(order, prompt: prompt);
    return 'Order for ${result.value.customer}';
  } on StructuredOutputException catch (error) {
    // The model answered, but no reply was usable.
    return switch (error.attempts.last.finishReason) {
      FinishReason.refused => 'The model refused.',
      FinishReason.cutOff => 'The reply was too long.',
      _ => 'The model did not give a usable order.',
    };
  } on ModelApiException catch (error) {
    // The service answered with an error.
    return switch (error.statusCode) {
      401 || 403 => 'The key was not accepted.',
      429 => 'Too many requests. Try again later.',
      _ => 'The service had a problem: ${error.message}',
    };
  } on http.ClientException {
    return 'No connection.';
  }
}
```

`ClientException` comes from [http](https://pub.dev/packages/http), so add that
package to your app if you want to catch it. An adapter that does not use HTTP has
errors of its own.

With `stream`, handle `Failed` as an event and the others in `onError`.

## Seeing what the model wrote

The exception keeps every attempt:

```dart
void explain(StructuredOutputException error) {
  for (final (i, attempt) in error.attempts.indexed) {
    print('Attempt ${i + 1}, ${attempt.finishReason.name}');
    print(attempt.text);
    attempt.issues.forEach(print);
  }
}
```

An issue has a `path` such as `$.items[0].count`, a `message`, and often an
`offset` into the text. Take care when you log replies, because they may repeat
what your user wrote.

## How a retry works

The retry sends the original request again, followed by up to five problems:

```text
An earlier reply was rejected because of these problems:
- $.city: missing required field
Write a new reply without them.
```

The rejected reply is left out, because small models have little room.

Change the number of retries with `StructuredKit(model, maxRetries: 2)`, or turn
them off with 0. Do not expect too much from them: in the
[benchmark](../benchmark/results/held_back.md), one retry raised valid replies
from 224 to 239 out of 360. Using the model's schema mode helped far more.

## Setting a time limit

The kit has no time limit of its own. Add one to the stream:

```dart
Future<Order> orderInTime(StructuredKit kit, String prompt) async {
  final events = kit
      .stream(order, prompt: prompt)
      .timeout(const Duration(seconds: 30));
  await for (final event in events) {
    switch (event) {
      case Done(:final result):
        return result.value;
      case Failed(:final error):
        throw error;
      case Filling() || Retrying():
    }
  }
  throw StateError('The stream ended without a result.');
}
```

This limits the wait between two events, not the whole reply. When it runs out,
the loop ends with a `TimeoutException` and the request is cancelled.

`kit.generate(...).timeout(...)` also stops waiting, but the request goes on in
the background.

## When the service is busy

The kit does not repeat a request that the service turned away, because only you
know how long your user will wait. This does it for "too many requests" and
"unavailable":

```dart
Future<StructuredResult<T>> generateWhenFree<T>(
  StructuredKit kit,
  ObjectShape<T> shape, {
  required String prompt,
  int tries = 3,
}) async {
  for (var attempt = 1; ; attempt++) {
    try {
      return await kit.generate(shape, prompt: prompt);
    } on ModelApiException catch (error) {
      final busy = error.statusCode == 429 || error.statusCode == 503;
      if (!busy || attempt == tries) rethrow;
      final seconds = int.tryParse(error.headers['retry-after'] ?? '');
      await Future<void>.delayed(Duration(seconds: seconds ?? 2 * attempt));
    }
  }
}
```

## Common issues

| Message | Likely cause | What to try |
| --- | --- | --- |
| `the reply has no JSON object` | The model wrote plain text | Use schema mode, or a larger model |
| `the reply was cut off by the token limit` | `maxOutputTokens` or the model's own limit is too low | Raise it, or ask for less |
| `the reply ended before the object was complete` | The model stopped early | The same, or use schema mode |
| `missing required field` | The value was not in the text | Make the field optional |
| `unexpected field` | The model added something | Describe the fields more clearly |
| `expected integer, got "25"` | The number was in quotes | Use schema mode |
| `unescaped quote inside the string` | The text contains quotes | Use schema mode |
| `missing comma after the value` | Broken JSON | Use schema mode |
| `the model refused to answer` | A safety rule of the model or its provider | Show a message. `attempt.text` may say why |
