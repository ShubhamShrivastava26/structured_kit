// Records model replies with a local Ollama server.
//
//   dart run bin/record.dart rules
//   dart run bin/record.dart heldBack
//
// Safe to stop and start again: replies already saved are skipped. It prints
// progress only and never the replies, so the held-back ones stay unread.
import 'dart:convert';
import 'dart:io';

// The replies must be recorded with the package's own prompt template.
// ignore: implementation_imports
import 'package:structured_kit/src/engine/prompt.dart';
import 'package:structured_kit_benchmark/prompts.dart';
import 'package:structured_kit_benchmark/reply.dart';

const models = ['qwen3.5:0.8b', 'gemma3:1b', 'granite4.1:3b'];

/// Other sampling settings stay at each model's defaults, because that is what
/// an app gets when it sets nothing. `num_predict` stops a runaway reply.
const _options = {'num_ctx': 4096, 'num_predict': 1024};

final _server = Uri.parse('http://localhost:11434');
final _client = HttpClient();

Future<void> main(List<String> arguments) async {
  final split = Split.values.byName(arguments[0]);
  final output = Directory(arguments.elementAtOrNull(1) ?? _folder(split));

  final version = (await _call('GET', '/api/version'))['version'];
  final tags = await _call('GET', '/api/tags');
  final prompts = buildPrompts().where((p) => p.split == split).toList();
  final jobs = [
    for (final model in models)
      for (final mode in Mode.values)
        for (final prompt in prompts) (model, mode, prompt),
  ];

  var done = 0;
  for (final (model, mode, prompt) in jobs) {
    final file = File(
      '${output.path}/${model.replaceAll(':', '_')}/${mode.name}/'
      '${prompt.id}.json',
    );
    if (!file.existsSync()) {
      final info = await _modelInfo(tags, model);
      final reply = await _record(model, mode, prompt, {
        'runtime': 'ollama $version',
        ...info,
      });
      reply.write(file);
    }
    done++;
    stdout.writeln('$done/${jobs.length} $model ${mode.name} ${prompt.id}');
  }
  _client.close();
}

String _folder(Split split) => switch (split) {
  Split.rules => 'replies/rules',
  // Ignored by Git until every reply is in.
  Split.heldBack => 'recording/held_back',
};

final _infoCache = <String, Map<String, Object?>>{};

Future<Map<String, Object?>> _modelInfo(
  Map<String, Object?> tags,
  String model,
) async {
  final cached = _infoCache[model];
  if (cached != null) return cached;
  final tag = (tags['models']! as List<Object?>)
      .cast<Map<String, Object?>>()
      .firstWhere((m) => m['name'] == model);
  final show = await _call('POST', '/api/show', {'model': model});
  final details = show['details']! as Map<String, Object?>;
  return _infoCache[model] = {
    'model_digest': tag['digest'],
    'parameter_size': details['parameter_size'],
    'quantization': details['quantization_level'],
    'model_defaults': show['parameters'],
  };
}

Future<RecordedReply> _record(
  String model,
  Mode mode,
  BenchmarkPrompt prompt,
  Map<String, Object?> info,
) async {
  final options = {..._options, 'seed': prompt.id.hashFixed};
  final messages = [
    {'role': 'user', 'content': buildPrompt(prompt.text, prompt.schema)},
  ];
  final request = await _client.postUrl(_server.resolve('/api/chat'));
  request.headers.contentType = ContentType.json;
  request.add(
    utf8.encode(
      jsonEncode({
        'model': model,
        'messages': messages,
        'stream': true,
        'think': false,
        'options': options,
        if (mode == Mode.schema) 'format': prompt.schema,
      }),
    ),
  );
  final response = await request.close();
  if (response.statusCode != 200) {
    throw HttpException(await response.transform(utf8.decoder).join());
  }

  final chunks = <String>[];
  Map<String, Object?>? last;
  await for (final line
      in response.transform(utf8.decoder).transform(const LineSplitter())) {
    final event = jsonDecode(line) as Map<String, Object?>;
    if (event['error'] != null) throw HttpException('${event['error']}');
    final message = event['message'] as Map<String, Object?>?;
    final text = message?['content'] as String? ?? '';
    if (text.isNotEmpty) chunks.add(text);
    if (event['done'] == true) last = event;
  }
  if (last == null) throw const HttpException('The reply ended early.');

  return RecordedReply({
    'prompt_id': prompt.id,
    'schema': prompt.schemaName,
    'split': prompt.split.name,
    'mode': mode.name,
    'model': model,
    ...info,
    'options': options,
    'think': false,
    'date': DateTime.now().toUtc().toIso8601String(),
    'messages': messages,
    'finish_reason': last['done_reason'],
    'prompt_tokens': last['prompt_eval_count'],
    'reply_tokens': last['eval_count'],
    'total_ms': (last['total_duration']! as int) ~/ 1000000,
    'chunks': chunks,
  });
}

Future<Map<String, Object?>> _call(
  String method,
  String path, [
  Object? body,
]) async {
  final request = await _client.openUrl(method, _server.resolve(path));
  if (body != null) request.add(utf8.encode(jsonEncode(body)));
  final response = await request.close();
  final text = await response.transform(utf8.decoder).join();
  if (response.statusCode != 200) throw HttpException(text);
  return jsonDecode(text) as Map<String, Object?>;
}

extension on String {
  /// A seed that is the same on every run and Dart version.
  int get hashFixed => codeUnits.fold(7, (h, c) => (h * 31 + c) % 1000003);
}
