# Benchmark

Prompts, saved model replies and scoring for `structured_kit`. This is a
separate project, so nothing here becomes a dependency of the package.

- `lib/prompts.dart` builds 160 prompts from known records: four schemas with 40
  prompts each. Ten per schema are for writing repair rules. The other 30 are
  held back and scored once, after the rules are frozen.
- `replies/rules/` holds the rule-writing replies, one file each, with the
  prompt, chunks, model, settings and date.
- `replies/held_back/` holds the other 720 replies.
- `replies/retries/` holds one retry for each reply that the package rejects and
  asks again about. A reply cut off by the token limit is not retried.
- `results/held_back.md` and `results/held_back.json` hold the scores for the
  held-back replies.
- `results/frozen.json` is a fingerprint of the repair rules, the scorer and the
  right answers, taken before the held-back replies were scored. Scoring stops
  if any of them has changed.
- `results/rule_failures.json` lists why those replies fail and which ones.
- `results/parser_comparison.json` compares the package's parser with partial_json
  on the rule-writing replies and on one written example of each mistake.

All names, orders and reviews are made up.

This project needs the Flutter SDK, because json_repair_flutter does.

Rebuild the scores from the saved replies. No model is needed:

```bash
dart run bin/score.dart
```

Rebuild the two files about the rule-writing replies:

```bash
dart run bin/count_failures.dart
dart run bin/compare_parsers.dart
```

Record replies with a local [Ollama](https://ollama.com) server. Replies already
saved are skipped, so it can be stopped and started again:

```bash
dart run bin/record.dart rules
dart run bin/record_retries.dart rules
```

## How a reply is scored

- **Raw:** `jsonDecode` reads the whole reply.
- **Extracted:** `jsonDecode` reads from the first `{` to the last `}`.
- **Repaired:** the package reads it without a retry.
- **Retried:** the package reads it, or the reply to its one retry.
- **Other packages** read the same reply once. Only their JSON reading is
  compared: the same separate schema check judges every value.

A valid value has a wrong field if anything in it differs from the known right
answer. Text must match exactly, so a missing accent or line break counts.

Try the package's OpenAI-compatible adapter on the same server and models:

```bash
dart run bin/check_live.dart
```
