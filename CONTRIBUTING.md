# Contributing

Bug reports, questions and pull requests are welcome.

## Report a problem

[Open an issue](https://github.com/ShubhamShrivastava26/structured_kit/issues) with:

- the model and how you reach it
- the raw reply, from `result.text` or `error.attempts.last.text`
- the shape, or the smallest part of it that shows the problem
- what you expected

Remove private data and API keys first.

Reports about `AnthropicModel`, `GeminiModel` and on-device models are especially
useful, because those have not been tried live.

## Set up

There are three projects in this repository:

| Folder | What it is | Needs |
| --- | --- | --- |
| `/` | The package | Dart 3.9 or later |
| `benchmark/` | Saved replies and scoring | Flutter |
| `example/` | The example app | Flutter with Dart 3.14 or later |

```bash
git clone https://github.com/ShubhamShrivastava26/structured_kit.git
```

```bash
cd structured_kit && dart pub get --no-example
```

## Before you open a pull request

These are the checks that CI runs. In the main folder:

```bash
dart format lib test
```

```bash
dart analyze --fatal-infos lib test
```

```bash
dart test
```

```bash
dart test -p node
```

The last one needs Node.js. In `benchmark/`:

```bash
flutter pub get && dart analyze --fatal-infos && dart test && dart run bin/score.dart --check
```

In `example/`:

```bash
flutter pub get && flutter analyze && flutter test
```

Please keep each pull request to one change, add a test for it, and start commit
summaries with `feat:`, `fix:`, `test:`, `docs:` or `chore:`.

## Suggest a repair

A repair needs all three:

1. **A real reply** from a model that shows the mistake.
2. **One clear meaning.** If it could be read in two ways, it stays an issue.
3. **A near miss:** a similar reply that must not be changed.

[Repairs](doc/repairs.md) explains the rule. Look at `test/parse/repair_test.dart` for
the format.

## The benchmark is frozen

`benchmark/results/frozen.json` holds a fingerprint of the parser, the checks and the
scorer. If one of those files changes, even in a comment, `score.dart --check` fails.
That is on purpose: the published results belong to exactly that code. So a change to
the parser needs a plan for the benchmark too. Please open an issue first.

## Change the guides

The Dart code in `doc/` and in the README is copied from files that are compiled and
tested. Change both together:

| Text | Code |
| --- | --- |
| `README.md`, `doc/getting-started.md` | `test/readme_snippets.dart` |
| `doc/flutter.md` | `example/test/guide_snippets.dart` |
| The other guides | `test/guides/` |

`dart test test/guides_test.dart` finds code that differs and links that do not work.
