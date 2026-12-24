# How it works

You do not need this to use the package. It is for people who want to understand,
trust or change it.

```mermaid
flowchart LR
    F[Fields] --> S[Shape]
    S -->|JSON Schema| K[StructuredKit]
    P[Prompt] --> K
    K -->|request| M[TextModel]
    M -->|pieces of text| J[Streaming parser]
    J -->|tree of values| C[Checks]
    C -->|typed fields so far| A[Your app]
    C -->|passed| A
    C -->|rejected: the issues| K
```

| Part | Where | What it does |
| --- | --- | --- |
| Parser | `lib/src/parse/` | Reads JSON in pieces, repairs it and reports |
| Shapes | `lib/src/shape/` | Describe data, check it and build your type |
| Engine | `lib/src/engine/` | Asks, streams and retries |
| Models | `lib/src/models/` | Talk to services over HTTP |
| Testing | `lib/src/testing/` | Play and record replies |

Only the model adapters use the `http` package. The rest is plain Dart.

## The parser

`jsonDecode` needs the whole text, and stops at the first mistake. This parser reads
one character at a time and remembers where it is, so a piece of text may end
anywhere: inside a word, a number or an escape such as `\u00e9`.

**The pieces do not matter.** The tests cut replies in many places and check that the
result is always the same. Reading a whole text is the same thing with one piece.

**It builds a tree as it reads.** Each value knows whether it is complete. That is
where `statusOf` and `peek` get their answers.

**It waits for proof.** After `"6"` in a text, the quote may be the end or a mistake
by the model. The parser decides when it sees what follows. A comma and then a proper
key prove that the text ended. Anything else is an issue. This is why a field is
marked complete a moment after its last character.

**It stops at the first problem it cannot repair.** Fields that were finished before
that are kept, so you still see them, and they are still checked. What comes after is
not read, because its meaning would be a guess.

## Shapes and checks

A field holds its name, its rules and its Dart type together. The JSON Schema, the
check of the final value and the preview while streaming all come from it, so they
cannot disagree.

All problems in a reply are collected, not only the first one. The model can then fix
them in one retry. If the reply broke off, the fields that are not there are not
reported as missing, because they may have been on their way.

## The engine

For each request, the engine:

1. adds the JSON Schema to your prompt, in every mode;
2. also passes the schema to the model, if it has a schema mode;
3. feeds each piece of text to the parser, and gives you a snapshot of the fields;
4. checks the result when the model stops;
5. finishes, or asks again with a list of problems.

**Why a schema mode is not enough.** It makes a model follow the structure. It does
not cover your own rules, values that `build` cannot use, refusals, or replies that
are cut off. It also gives no typed fields while the text arrives.

**Cancelling is immediate.** The engine uses a `StreamController`. An `async*` function
would only notice a cancelled stream when the model sends something more.

## Why it does not guess

A repaired value looks exactly like a correct one. If the package guessed wrongly,
nobody would notice. So a repair is allowed only when the mistake has one meaning, and
each one is reported.

The cost is that some replies are rejected that another tool would accept. In the
[benchmark](../benchmark/results/held_back.md), json_repair_flutter read 228 of 360
replies and this package read 224 without a retry. But 109 of the 228 had every field
right, against 115 of the 224.

## How it is tested

- **Every split:** replies are cut into pieces in many places and must give the same
  result.
- **Every cut-off:** a reply is broken off in many places. The parser must never throw
  or show a value that later changes.
- **Valid JSON:** the result must match `jsonDecode`.
- **Near misses:** each repair has an example that looks similar and must be left alone.
- **Real replies:** 240 saved replies are read in the tests.
- **JavaScript:** the tests also run as JavaScript, where numbers behave differently.

The benchmark is separate. Its repair rules were frozen before the other 720 replies
were scored.
