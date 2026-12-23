import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../engine/text_model.dart';
import 'model_api_exception.dart';

/// Turns one event of a reply, already decoded, into chunks.
typedef ReadEvent = Iterable<ModelChunk> Function(Map<String, Object?> event);

/// Sends [body] and reads the reply's server-sent events with [read].
///
/// The request is sent when the stream is listened to. Cancelling stops it at
/// once, even before the reply starts. Without a [client], one is made for
/// this request and closed after it.
Stream<ModelChunk> streamReply({
  required http.Client? client,
  required Uri url,
  required Map<String, String> headers,
  required Map<String, Object?> body,
  required ReadEvent read,
}) {
  final cancelled = Completer<void>();
  late final StreamController<ModelChunk> chunks;

  Future<void> send() async {
    final sender = client ?? http.Client();
    try {
      final request =
          http.AbortableRequest('POST', url, abortTrigger: cancelled.future)
            ..headers.addAll({'content-type': 'application/json', ...headers})
            ..body = jsonEncode(body);
      final response = await sender.send(request);
      if (response.statusCode != 200) {
        throw ModelApiException.fromBody(
          await response.stream.bytesToString(),
          statusCode: response.statusCode,
          headers: response.headers,
        );
      }
      // Any error is the last thing the app hears of this reply.
      await chunks.addStream(
        response.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .transform(_eventData())
            .expand((data) => read(_decode(data))),
        cancelOnError: true,
      );
    } catch (error, trace) {
      // After a cancel nobody is listening, and this does nothing.
      chunks.addError(error, trace);
    } finally {
      if (client == null) sender.close();
      unawaited(chunks.close());
    }
  }

  chunks = StreamController(
    onListen: send,
    onCancel: () {
      if (!cancelled.isCompleted) cancelled.complete();
    },
  );
  return chunks.stream;
}

/// Joins the `data` lines of each server-sent event.
///
/// The event's name is not needed: every API here repeats it in the data.
StreamTransformer<String, String> _eventData() {
  final data = <String>[];
  void flush(EventSink<String> sink) {
    if (data.isEmpty) return;
    sink.add(data.join('\n'));
    data.clear();
  }

  return StreamTransformer.fromHandlers(
    handleData: (line, sink) {
      if (line.isEmpty) {
        flush(sink);
      } else if (line.startsWith('data:')) {
        final value = line.substring(5);
        data.add(value.startsWith(' ') ? value.substring(1) : value);
      }
    },
    handleDone: (sink) {
      // Some servers leave out the last blank line.
      flush(sink);
      sink.close();
    },
  );
}

Map<String, Object?> _decode(String data) {
  // How OpenAI-compatible servers say goodbye.
  if (data == '[DONE]') return const {};
  final event = jsonDecode(data);
  if (event is! Map<String, Object?>) {
    throw FormatException('Expected a JSON object in the reply', data);
  }
  // Every API here reports trouble in the middle of a reply like this.
  if (event['error'] != null) throw ModelApiException.fromBody(data);
  return event;
}

/// [base] with [path] added, keeping any query it has.
Uri addPath(Uri base, String path) =>
    base.replace(path: '${base.path.replaceFirst(RegExp(r'/+$'), '')}/$path');

/// [body] with [options] added. Objects are joined, so an option can sit
/// beside a field that the adapter sets in the same object.
Map<String, Object?> withOptions(
  Map<String, Object?> body,
  Map<String, Object?> options,
) => {
  ...body,
  for (final MapEntry(:key, :value) in options.entries)
    key: switch ((body[key], value)) {
      (final Map<String, Object?> ours, final Map<String, Object?> theirs) =>
        withOptions(ours, theirs),
      _ => value,
    },
};
