import 'dart:io';

import 'package:structured_kit/structured_kit.dart';
import 'package:structured_kit/testing.dart';
import 'package:structured_kit_benchmark/reply.dart';
import 'package:test/test.dart';

void main() {
  test(
    'the venue of every valid event fills in before it is complete',
    () async {
      final city = Field.string('city');
      final name = Field.string('name');
      final venue = Field.object(
        'venue',
        Shape.object(
          fields: [name, city],
          build: (read) => (read(name), read(city)),
        ),
      );
      final shape = Shape.object(
        fields: [
          Field.string('title'),
          Field.string('date'),
          Field.boolean('online'),
          venue,
          Field.list('speakers', Shape.string()),
          Field.integer('capacity', min: 1).optional(),
        ],
        build: (read) => read(venue),
      );

      var checked = 0;
      for (final reply in readReplies(Directory('replies/rules'))) {
        if (reply.json['schema'] != 'event') continue;
        final id = '${reply.model} ${reply.mode.name} ${reply.promptId}';
        final kit = StructuredKit(
          ReplayModel([SavedReply(reply.chunks)]),
          maxRetries: 0,
        );
        final early = <String>{};
        await for (final event in kit.stream(shape, prompt: '')) {
          switch (event) {
            case Filling(:final fields):
              final view = fields.object(venue);
              if (fields.statusOf(venue) == FieldStatus.streaming) {
                early.add(view.peek(name) ?? '');
              } else if (fields.peek(venue) case final whole?) {
                expect((view.peek(name), view.peek(city)), whole, reason: id);
              }
            case Done(:final result):
              expect(early, contains(result.value.$1), reason: id);
              checked++;
            case Retrying() || Failed():
          }
        }
      }
      expect(checked, greaterThan(30));
    },
  );
}
