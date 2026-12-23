@TestOn('vm')
library;

import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:structured_kit/models.dart';
import 'package:structured_kit/structured_kit.dart';
import 'package:test/test.dart';

const _request = ModelRequest([ModelMessage(MessageRole.user, 'Hi')]);

String _event(String text) =>
    'data: {"choices":[{"index":0,"delta":{"content":"$text"}}]}';

/// A model on a real local server that answers with [reply].
Future<OpenAICompatibleModel> _serve(
  FutureOr<void> Function(HttpResponse response) reply,
) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  addTearDown(() => server.close(force: true));
  server.listen((request) async {
    request.response.bufferOutput = false;
    try {
      await request.drain<void>();
      await reply(request.response);
    } on Object {
      // The client left.
    }
  });
  return OpenAICompatibleModel(
    baseUrl: Uri.parse('http://127.0.0.1:${server.port}/v1'),
    model: 'm',
  );
}

Future<List<String>> _texts(Stream<ModelChunk> chunks) async => [
  await for (final chunk in chunks)
    if (chunk is TextChunk) chunk.text,
];

void main() {
  test('text arrives before the reply has ended', () async {
    final more = Completer<void>();
    final model = await _serve((response) async {
      response.write('${_event('a')}\n\n');
      await more.future;
      response.write('${_event('b')}\n\n');
      await response.close();
    });
    final texts = <String>[];
    await for (final chunk in model.generate(_request)) {
      texts.add((chunk as TextChunk).text);
      if (!more.isCompleted) more.complete();
    }
    expect(texts, ['a', 'b']);
  });

  test('comments, CRLF, split data and a missing last line', () async {
    final model = await _serve((response) async {
      response
        ..write(': hello\r\n\r\nevent: x\r\n${_event('a')}\r\n\r\n')
        ..write('data: {"choices":[{"index":0,\ndata:"delta":')
        ..write('{"content":"b"}}]}\n\n')
        ..write(_event('c'));
      await response.close();
    });
    expect(await _texts(model.generate(_request)), ['a', 'b', 'c']);
  });

  for (final started in [false, true]) {
    test(
      'cancelling ${started ? 'during' : 'before'} the reply stops the request',
      () async {
        final asked = Completer<void>();
        final left = Completer<void>();
        final model = await _serve((response) async {
          final socket = await response.detachSocket(writeHeaders: started);
          // Stopping the request may reset the connection.
          socket.done.ignore();
          socket.listen(
            (_) {},
            onError: (_) {},
            onDone: () {
              left.complete();
              socket.destroy();
            },
          );
          if (started) socket.write('${_event('a')}\n\n');
          asked.complete();
        });
        final errors = <Object>[];
        final reply = model
            .generate(_request)
            .listen((_) {}, onError: errors.add);
        await asked.future;
        await reply.cancel();
        await left.future.timeout(const Duration(seconds: 5));
        expect(errors, isEmpty);
      },
    );
  }

  test('an error in the middle of a reply ends it', () async {
    final model = await _serve((response) async {
      response
        ..write('${_event('a')}\n\n')
        ..write('data: {"error":{"message":"overloaded"}}\n\n')
        ..write('${_event('b')}\n\n');
      await response.close();
    });
    await expectLater(
      model.generate(_request).map((chunk) => (chunk as TextChunk).text),
      emitsInOrder([
        'a',
        emitsError(
          isA<ModelApiException>()
              .having((e) => e.message, 'message', 'overloaded')
              .having((e) => e.statusCode, 'statusCode', null),
        ),
        emitsDone,
      ]),
    );
  });

  test('a lost connection reaches the app', () async {
    final model = await _serve((response) async {
      final socket = await response.detachSocket();
      socket.write('5\r\nabc');
      await socket.flush();
      socket.destroy();
    });
    await expectLater(
      _texts(model.generate(_request)),
      throwsA(isA<http.ClientException>()),
    );
  });

  test('a server that is not there reaches the app', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final port = server.port;
    await server.close();
    final model = OpenAICompatibleModel(
      baseUrl: Uri.parse('http://127.0.0.1:$port/v1'),
      model: 'm',
    );
    await expectLater(
      _texts(model.generate(_request)),
      throwsA(isA<http.ClientException>()),
    );
  });

  test('error pages that are not JSON are shown as they are', () {
    String message(String body) => ModelApiException.fromBody(body).message;
    expect(message('<h1>Bad gateway</h1>'), '<h1>Bad gateway</h1>');
    expect(message('{"error":"no model"}'), 'no model');
    expect(message('{"error":{"code":1}}'), '{"error":{"code":1}}');
    expect(message(' '), 'no details');
  });
}
