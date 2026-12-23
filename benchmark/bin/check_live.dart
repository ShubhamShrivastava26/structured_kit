// Tries the OpenAI-compatible adapter on a local Ollama server.
//
//   dart run bin/check_live.dart
//   dart run bin/check_live.dart --save    also saves the raw responses that
//                                          the package's tests read
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:structured_kit/models.dart';
import 'package:structured_kit/structured_kit.dart';

final _title = Field.string('title', description: 'Short dish name');
final _minutes = Field.integer('minutes', min: 1);
final _level = Field.enumeration('level', _Level.values);
final _steps = Field.list('steps', Shape.string(), minItems: 1);
final _note = Field.string('note').optional();

enum _Level { easy, medium, hard }

final _recipe = Shape.object<String>(
  fields: [_title, _minutes, _level, _steps, _note],
  build: (read) =>
      '${read(_title)}, ${read(_minutes)} min, ${read(_level).name}, '
      '${read(_steps).length} steps, note: ${read(_note)}',
);

const _prompt = 'A quick dal for two, in three short steps.';
final _server = Uri.parse('http://localhost:11434/v1');
var _failures = 0;

Future<void> main(List<String> arguments) async {
  final client = _SavingClient();
  OpenAICompatibleModel model(String name) => OpenAICompatibleModel(
    baseUrl: _server,
    model: name,
    // Off, as in the benchmark. Models without thinking accept this too.
    options: const {'temperature': 0, 'seed': 7, 'reasoning_effort': 'none'},
    client: client,
  );

  String? normal;
  for (final name in ['granite4.1:3b', 'gemma3:1b', 'qwen3.5:0.8b']) {
    for (final mode in [SchemaMode.native, SchemaMode.prompt]) {
      await _check('$name, ${mode.name} mode', () async {
        final kit = StructuredKit(
          model(name),
          schemaMode: mode,
          maxOutputTokens: 512,
        );
        final result = await kit.generate(_recipe, prompt: _prompt);
        normal ??= client.last;
        return '${result.value} (attempts: ${result.attempts}, '
            'repairs: ${result.repairs.length})';
      });
    }
  }

  String? cutOff;
  await _check('a reply cut off by the token limit', () async {
    try {
      await StructuredKit(
        model('granite4.1:3b'),
        maxOutputTokens: 12,
      ).generate(_recipe, prompt: _prompt);
    } on StructuredOutputException catch (error) {
      cutOff = client.last;
      final attempt = error.attempts.single;
      if (attempt.finishReason == FinishReason.cutOff) return 'reported';
    }
    throw StateError('It was not reported as cut off.');
  });

  String? apiError;
  await _check('a model that is not installed', () async {
    try {
      await StructuredKit(
        model('no-such-model'),
      ).generate(_recipe, prompt: _prompt);
    } on ModelApiException catch (error) {
      apiError = client.last;
      return '$error';
    }
    throw StateError('No error was thrown.');
  });

  await _check('cancelling a reply', () async {
    final events = StreamIterator(
      StructuredKit(
        model('granite4.1:3b'),
      ).stream(_recipe, prompt: 'A feast with forty long steps.'),
    );
    await events.moveNext();
    final watch = Stopwatch()..start();
    await events.cancel();
    return 'stopped in ${watch.elapsedMilliseconds} ms';
  });

  client.close();
  if (_failures > 0) {
    exitCode = 1;
  } else if (arguments.contains('--save')) {
    final folder = Directory('../test/models/responses/recorded');
    folder.createSync(recursive: true);
    File('${folder.path}/ollama-normal.sse').writeAsStringSync(normal!);
    File('${folder.path}/ollama-cut-off.sse').writeAsStringSync(cutOff!);
    File('${folder.path}/ollama-error.json').writeAsStringSync(apiError!);
  }
}

Future<void> _check(String name, Future<String> Function() run) async {
  try {
    stdout.writeln('ok    $name: ${await run()}');
  } catch (error) {
    _failures++;
    stdout.writeln('FAIL  $name: $error');
  }
}

/// Keeps the text of the last response.
final class _SavingClient extends http.BaseClient {
  final _inner = http.Client();
  final _bytes = <int>[];

  String get last => utf8.decode(_bytes);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    _bytes.clear();
    final response = await _inner.send(request);
    return http.StreamedResponse(
      response.stream.map((chunk) {
        _bytes.addAll(chunk);
        return chunk;
      }),
      response.statusCode,
      headers: response.headers,
    );
  }

  @override
  void close() => _inner.close();
}
