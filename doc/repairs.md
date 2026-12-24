# Repairs

Models sometimes write JSON that is slightly wrong. The rule here is simple:

> **Repair a mistake only if it has one clear meaning. Report every repair. Reject
> everything else.**

<img src="repair.gif" width="300" alt="A reply inside a code fence fills in a recipe card, and the raw reply marks the code fence as a repair.">

In the example app, the raw reply marks each repair where it was made.

## What is repaired

| Mistake | Reply | Reported as |
| --- | --- | --- |
| Code fence | `` ```json⏎{"a": 1}⏎``` `` | code fence |
| Text around the object | `` Here you go: {"a": 1} `` | text around the object |
| Thinking | `` <think>Let me see</think>{"a": 1} `` | thinking tags |
| Trailing comma | `` {"a": [1, 2,]} `` | trailing comma |
| Comment | `` {"a": 1 /* one */} `` | comment |
| Single quotes | `` {"a": 'x'} `` | single quotes |
| Curly quotes | `` {"a": “x”} `` | curly quotes |
| Key without quotes | `` {a: 1} `` | unquoted key |
| Python words | `` {"a": True, "b": None} `` | Python literal |
| Line break in text | `` {"a": "x⏎y"} `` | raw line break |

⏎ stands for a line break. The same characters inside a proper string are never
touched, so `"https://example.com"` is not read as a comment.

## What is rejected

| Mistake | Reply | Issue |
| --- | --- | --- |
| Missing comma | `` {"a": 1 "b": 2} `` | `$.a: missing comma after the value` |
| Unescaped quote | `` {"a": "6" round"} `` | `$.a: unescaped quote inside the string` |
| Cut off | `` {"a": 1, "b": "x `` | `$.b: the reply ended before the object was complete` |
| Two objects | `` {"a": 1} {"a": 2} `` | `$: the reply has more than one JSON object` |
| A list | `` [{"a": 1}] `` | `$: expected an object, got a list` |
| No JSON | `` I cannot help with that. `` | `$: the reply has no JSON object` |

Each of these could be "fixed", but only by guessing. In `"6" round"`, the text may
end after the 6 or after `round`. A wrong guess gives your app a value that looks
fine and is not, so the model is asked again instead.

Types are not converted either: `"25"` is not accepted for an integer.

## Seeing the repairs

They are in `result.repairs`, in every `Filling` event, and in the result of
`shape.parse`:

```dart
void showRepairs(String reply) {
  final result = address.parse(reply);
  for (final repair in result.repairs) {
    final original = reply.substring(repair.start, repair.end);
    print('${repair.rule.label} at ${repair.path}: $original');
  }
}
```

For the reply `Here you go: {street: 'MG Road 12', "city": "Pune",}` it prints:

```text
text around the object at $: Here you go:
unquoted key at $: street
single quotes at $.street: 'MG Road 12'
trailing comma at $: ,
```

`start` and `end` are positions in the raw text, so you can highlight a repair.

It is worth counting them in your app. Many repairs mean that a model or prompt
needs a closer look:

```dart
void logRepairs(StructuredResult<Object?> result) {
  if (result.repairs.isEmpty) return;
  final rules = {for (final repair in result.repairs) repair.rule.label};
  print('Repaired: ${rules.join(', ')}');
}
```

## How often are they needed?

Rarely, with the models we tried. Three small models wrote 1,140 saved replies for
the [benchmark](../benchmark). Code fences were common when the schema was only in
the prompt. Apart from those, there were three replies with text around the object
and one with a raw line break. None needed the other repairs, which are tested on
written examples. In schema mode, no reply needed any repair.
