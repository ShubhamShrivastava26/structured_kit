# Benchmark

Prompts, saved model replies and scoring for `structured_kit`. This is a
separate project, so nothing here becomes a dependency of the package.

- `lib/prompts.dart` builds 160 prompts from known records: four schemas with 40
  prompts each. Ten per schema are for writing repair rules. The other 30 are
  held back and scored once, after the rules are frozen.
- `replies/rules/` holds the rule-writing replies, one file each, with the
  prompt, chunks, model, settings and date.
- `results/rule_failures.json` lists why those replies fail and which ones.
- `results/parser_comparison.json` compares the package's parser with partial_json
  on the rule-writing replies and on one written example of each mistake.

All names, orders and reviews are made up.

Rebuild both results files from the saved replies. No model is needed:

```bash
dart run bin/count_failures.dart
dart run bin/compare_parsers.dart
```

Record replies with a local [Ollama](https://ollama.com) server. Replies already
saved are skipped, so it can be stopped and started again:

```bash
dart run bin/record.dart rules
```

Try the package's OpenAI-compatible adapter on the same server and models:

```bash
dart run bin/check_live.dart
```
