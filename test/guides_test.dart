// Checks that the guides in doc/ match tested code, that their links work, and
// that the code does what the guides say.
@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:structured_kit/models.dart';
import 'package:structured_kit/structured_kit.dart';
import 'package:structured_kit/testing.dart';
import 'package:test/test.dart';

import 'guides/describing_data.dart';
import 'guides/errors.dart';
import 'guides/models.dart' as models;
import 'guides/repairs.dart';
import 'guides/streaming.dart';
import 'guides/testing.dart' as testing;

const _codeOf = {
  'getting-started.md': 'test/readme_snippets.dart',
  'describing-data.md': 'test/guides/describing_data.dart',
  'streaming.md': 'test/guides/streaming.dart',
  'errors-and-retries.md': 'test/guides/errors.dart',
  'repairs.md': 'test/guides/repairs.dart',
  'models.md': 'test/guides/models.dart',
  'flutter.md': 'example/test/guide_snippets.dart',
  'testing.md': 'test/guides/testing.dart',
};

const _order =
    '{"customer":"Asha","priority":"high",'
    '"address":{"street":"MG Road 12","city":"Pune"},'
    '"items":[{"name":"Dosa","count":2}],"note":null}';

Future<List<String>> _printed(FutureOr<void> Function() run) async {
  final lines = <String>[];
  await runZoned(
    () async => run(),
    zoneSpecification: ZoneSpecification(
      print: (_, _, _, line) => lines.add(line),
    ),
  );
  return lines;
}

/// A model that never answers, and says when it is cancelled.
final class _SilentModel implements TextModel {
  bool cancelled = false;

  @override
  bool get supportsSchema => false;

  @override
  Stream<ModelChunk> generate(ModelRequest request) =>
      StreamController<ModelChunk>(onCancel: () => cancelled = true).stream;
}

final class _Engine implements models.SomeEngine {
  @override
  Stream<String> reply(String prompt, {int? maxTokens}) =>
      Stream.fromIterable(['{"street":"A",', '"city":"B"}']);
}

void main() {
  final pages = [
    File('README.md'),
    File('CONTRIBUTING.md'),
    File('example/README.md'),
    File('benchmark/README.md'),
    ...Directory(
      'doc',
    ).listSync().whereType<File>().where((file) => file.path.endsWith('.md')),
  ];

  String flat(String code) =>
      code.split('\n').map((line) => line.trim()).join('\n');

  group('code in', () {
    for (final page in pages.where((page) => page.path.startsWith('doc/'))) {
      test(page.path, () {
        final source = _codeOf[page.uri.pathSegments.last];
        final blocks = RegExp(
          r'```dart\n(.*?)\n```',
          dotAll: true,
        ).allMatches(page.readAsStringSync()).map((match) => match[1]!);
        if (source == null) return expect(blocks, isEmpty);
        final tested = flat(File(source).readAsStringSync());
        expect(blocks, isNotEmpty);
        for (final block in blocks) {
          expect(tested, contains(flat(block)));
        }
      });
    }
  });

  group('links in', () {
    String anchor(String heading) => heading
        .toLowerCase()
        .replaceAll(RegExp(r'[^\w\- ]'), '')
        .replaceAll(' ', '-');
    for (final page in pages) {
      test(page.path, () {
        final text = page.readAsStringSync();
        final links = [
          for (final match in RegExp(r'\]\(([^)\s]+)\)').allMatches(text))
            match[1]!,
          for (final match in RegExp('src="([^"]+)"').allMatches(text))
            match[1]!,
        ];
        for (final link in links) {
          if (link.startsWith('http')) continue;
          final [path, ...rest] = link.split('#');
          final target = path.isEmpty ? page.path : _resolve(page, path);
          expect(
            FileSystemEntity.typeSync(target),
            isNot(FileSystemEntityType.notFound),
            reason: link,
          );
          if (rest.isEmpty) continue;
          final headings = RegExp(r'^#+ (.+)$', multiLine: true)
              .allMatches(File(target).readAsStringSync())
              .map((match) => anchor(match[1]!));
          expect(headings, contains(rest.single), reason: link);
        }
      });
    }
  });

  group('describing data', () {
    List<String> issues(ObjectShape<Object?> shape, String reply) => [
      for (final issue in (shape.parse(reply) as Rejected).issues) '$issue',
    ];

    test('the order is read', () {
      final value = (order.parse(_order) as Accepted<Order>).value;
      expect(value.address.city, 'Pune');
      expect(value.items.single.count, 2);
      expect(value.note, isNull);
    });

    test('the messages are the ones shown', () {
      final guide = File('doc/describing-data.md').readAsStringSync();
      final shown = [
        ...issues(range, '{"from":5,"to":2}'),
        ...issues(visit, '{"day":"next week"}'),
        ...issues(orderItem, '{"name":"Dosa","count":"2"}'),
        ...issues(orderItem, '{"name":"Dosa","count":2,"size":"L"}'),
      ];
      expect(shown, hasLength(4));
      for (final line in shown) {
        expect(guide, contains(line));
      }
    });

    test('the schema is the one shown', () {
      final guide = File('doc/describing-data.md').readAsStringSync();
      final json = RegExp(
        r'```json\n(.*?)\n```',
        dotAll: true,
      ).firstMatch(guide)![1]!;
      expect(jsonDecode(json), orderItem.toJsonSchema());
    });

    test('an existing schema works, and can be peeked', () async {
      expect(
        (person.parse('{"name":"Asha"}') as Accepted<Person>).value.age,
        isNull,
      );
      final model = ReplayModel([
        SavedReply(['{"age":30,"name":"As', 'ha"}']),
      ]);
      final events = await StructuredKit(
        model,
      ).stream(person, prompt: 'x').toList();
      expect((events.first as Filling).fields.peek<int?>(ageField), 30);
    });
  });

  group('streaming', () {
    test('the events are shown', () async {
      final lines = await _printed(
        () => showOrder(
          StructuredKit(
            ReplayModel([
              SavedReply(['{"customer":"As']),
              SavedReply([_order]),
            ]),
          ),
        ),
      );
      expect(lines.first, 'As (streaming)');
      expect(lines[1], startsWith('Trying again: '));
      expect(lines.last, 'Order for Asha');
    });

    test('nested fields are shown while they arrive', () async {
      const cut = '"count":2},{"na';
      final model = ReplayModel([
        SavedReply([
          '{"customer":"Asha","priority":"high","address":{"street":"MG",'
              '"city":"Pu',
          'ne"},"items":[{"name":"Dosa",$cut',
        ]),
      ]);
      final fillings = <PartialFields>[
        await for (final event in StructuredKit(
          model,
          maxRetries: 0,
        ).stream(order, prompt: 'x'))
          if (event case Filling(:final fields)) fields,
      ];
      expect(await _printed(() => showNested(fillings.first)), ['City: Pu']);
      expect(await _printed(() => showNested(fillings.last)), [
        'City: Pune',
        '2 x Dosa',
        '? x ...',
      ]);
      expect(noteLine(fillings.last), 'Note: waiting');
    });

    test('stopping cancels the request', () async {
      final model = _SilentModel();
      final screen = OrderScreen(StructuredKit(model))..start('x');
      await screen.stop();
      expect(model.cancelled, isTrue);
    });
  });

  group('errors', () {
    StructuredKit answering(http.Client client) => StructuredKit(
      OpenAICompatibleModel(
        baseUrl: Uri.parse('http://localhost/v1'),
        model: 'm',
        client: client,
      ),
    );
    Future<String> replying(FinishReason reason) => takeOrder(
      StructuredKit(
        ReplayModel([
          for (var i = 0; i < 2; i++) SavedReply(['No.'], finishReason: reason),
        ]),
      ),
      'x',
    );

    test('each one gets its message', () async {
      expect(await replying(FinishReason.refused), 'The model refused.');
      expect(await replying(FinishReason.cutOff), 'The reply was too long.');
      expect(await replying(FinishReason.complete), contains('usable'));
      expect(
        await takeOrder(
          answering(MockClient((_) async => http.Response('', 401))),
          'x',
        ),
        'The key was not accepted.',
      );
      expect(
        await takeOrder(
          answering(
            MockClient((_) async => throw http.ClientException('gone')),
          ),
          'x',
        ),
        'No connection.',
      );
    });

    test('a timeout stops the request', () async {
      final model = _SilentModel();
      final events = StructuredKit(
        model,
      ).stream(order, prompt: 'x').timeout(const Duration(milliseconds: 20));
      await expectLater(() async {
        await for (final _ in events) {}
      }(), throwsA(isA<TimeoutException>()));
      expect(model.cancelled, isTrue);
    });

    test('a busy service is asked again', () async {
      var calls = 0;
      final kit = answering(
        MockClient((_) async {
          if (++calls == 1) {
            return http.Response('', 429, headers: {'retry-after': '0'});
          }
          final chunk = {
            'choices': [
              {
                'delta': {'content': '{"street":"A","city":"B"}'},
                'finish_reason': 'stop',
              },
            ],
          };
          return http.Response('data: ${jsonEncode(chunk)}\n\n', 200);
        }),
      );
      final result = await generateWhenFree(kit, address, prompt: 'x');
      expect((result.value.city, calls), ('B', 2));
    });
  });

  test('repairs are reported as shown', () async {
    final guide = File('doc/repairs.md').readAsStringSync();
    final lines = await _printed(
      () => showRepairs(
        "Here you go: {street: 'MG Road 12', \"city\": \"Pune\",}",
      ),
    );
    expect(lines, hasLength(4));
    expect(guide, contains(lines.join('\n')));
  });

  test('every example in the repairs table is true', () {
    final guide = File('doc/repairs.md').readAsStringSync();
    final shape = Shape.fromJsonSchema({'type': 'object'}, decode: (j) => j);
    final rows = RegExp(
      r'^\| ([^|]+) \| `` (.+?) `` \| ([^|]+) \|$',
      multiLine: true,
    ).allMatches(guide).toList();
    final seen = <String>{};
    for (final row in rows) {
      final result = shape.parse(row[2]!.replaceAll('⏎', '\n'));
      final expected = row[3]!.trim();
      switch (result) {
        case Accepted(:final repairs):
          expect(repairs.first.rule.label, expected, reason: row[2]);
          seen.add(expected);
        case Rejected(:final issues):
          expect('`${issues.first}`', expected, reason: row[2]);
      }
    }
    expect(seen, {for (final rule in RepairRule.values) rule.label});
  });

  test('an adapter of your own works', () async {
    final result = await StructuredKit(
      models.SomeEngineModel(_Engine()),
    ).generate(address, prompt: 'x');
    expect(result.value.city, 'B');
  });

  group('testing guide:', testing.main);
}

String _resolve(File page, String link) =>
    Uri.directory(page.parent.path).resolve(link).toFilePath();
