/// Records replies from a local Ollama server.
library;

import 'dart:convert';
import 'dart:io';

import 'prompts.dart';
import 'reply.dart';

const models = ['qwen3.5:0.8b', 'gemma3:1b', 'granite4.1:3b'];

/// Other sampling settings stay at each model's defaults, because that is what
/// an app gets when it sets nothing. `num_predict` stops a runaway reply.
const _options = {'num_ctx': 4096, 'num_predict': 1024};

final _server = Uri.parse('http://localhost:11434');
final _client = HttpClient();

/// Ends the connections, so that a script can exit.
void closeConnections() => _client.close();

/// Where the reply to [promptId] is kept under [folder].
File replyFile(String folder, String model, Mode mode, String promptId) =>
    File('$folder/${model.replaceAll(':', '_')}/${mode.name}/$promptId.json');

final _version = _call('GET', '/api/version').then((json) => json['version']);

final _infoCache = <String, Map<String, Object?>>{};

Future<Map<String, Object?>> _modelInfo(String model) async {
  final cached = _infoCache[model];
  if (cached != null) return cached;
  final tags = await _call('GET', '/api/tags');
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

/// Asks [model] for [message] and records the reply.
Future<RecordedReply> record(
  String model,
  Mode mode,
  BenchmarkPrompt prompt,
  String message,
) async {
  final info = {
    'runtime': 'ollama ${await _version}',
    ...await _modelInfo(model),
  };
  final options = {..._options, 'seed': prompt.id._hashFixed};
  final messages = [
    {'role': 'user', 'content': message},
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
  int get _hashFixed => codeUnits.fold(7, (h, c) => (h * 31 + c) % 1000003);
}
