// The code in doc/streaming.md. guides_test.dart checks that they match.

import 'dart:async';

import 'package:structured_kit/structured_kit.dart';

import 'describing_data.dart';

// Events

Future<void> showOrder(StructuredKit kit) async {
  final events = kit.stream(order, prompt: 'Two dosas for Asha, to Pune');
  await for (final event in events) {
    switch (event) {
      case Filling(:final fields):
        print('${fields.peek(customer)} (${fields.statusOf(customer).name})');
      case Retrying(:final issues):
        print('Trying again: $issues');
      case Done(:final result):
        print('Order for ${result.value.customer}');
      case Failed(:final error):
        print('No order: ${error.attempts.last.issues}');
    }
  }
}

// Nested

void showNested(PartialFields fields) {
  final address = fields.object(deliverTo);
  print('City: ${address.peek(city) ?? 'not yet'}');

  for (final item in fields.items(items)) {
    print('${item.peek(itemCount) ?? '?'} x ${item.peek(itemName) ?? '...'}');
  }
}

// Optional

String noteLine(PartialFields fields) {
  final text = fields.peek(note);
  return switch (fields.statusOf(note)) {
    FieldStatus.waiting => 'Note: waiting',
    FieldStatus.streaming => 'Note: $text',
    FieldStatus.complete => text == null ? 'No note' : 'Note: $text',
  };
}

// Cancel

class OrderScreen {
  OrderScreen(this.kit);

  final StructuredKit kit;
  StreamSubscription<StructuredEvent<Order>>? _events;

  void start(String prompt) {
    _events?.cancel();
    _events = kit
        .stream(order, prompt: prompt)
        .listen(show, onError: (Object error) => print('No reply: $error'));
  }

  Future<void> stop() async => _events?.cancel();

  void show(StructuredEvent<Order> event) => print(event);
}
