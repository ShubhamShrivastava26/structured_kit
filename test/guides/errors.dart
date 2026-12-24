// The code in doc/errors-and-retries.md. guides_test.dart checks that they
// match.

import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:structured_kit/models.dart';
import 'package:structured_kit/structured_kit.dart';

import 'describing_data.dart';

// Every error

Future<String> takeOrder(StructuredKit kit, String prompt) async {
  try {
    final result = await kit.generate(order, prompt: prompt);
    return 'Order for ${result.value.customer}';
  } on StructuredOutputException catch (error) {
    // The model answered, but no reply was usable.
    return switch (error.attempts.last.finishReason) {
      FinishReason.refused => 'The model refused.',
      FinishReason.cutOff => 'The reply was too long.',
      _ => 'The model did not give a usable order.',
    };
  } on ModelApiException catch (error) {
    // The service answered with an error.
    return switch (error.statusCode) {
      401 || 403 => 'The key was not accepted.',
      429 => 'Too many requests. Try again later.',
      _ => 'The service had a problem: ${error.message}',
    };
  } on http.ClientException {
    return 'No connection.';
  }
}

// Attempts

void explain(StructuredOutputException error) {
  for (final (i, attempt) in error.attempts.indexed) {
    print('Attempt ${i + 1}, ${attempt.finishReason.name}');
    print(attempt.text);
    attempt.issues.forEach(print);
  }
}

// Timeout

Future<Order> orderInTime(StructuredKit kit, String prompt) async {
  final events = kit
      .stream(order, prompt: prompt)
      .timeout(const Duration(seconds: 30));
  await for (final event in events) {
    switch (event) {
      case Done(:final result):
        return result.value;
      case Failed(:final error):
        throw error;
      case Filling() || Retrying():
    }
  }
  throw StateError('The stream ended without a result.');
}

// Busy service

Future<StructuredResult<T>> generateWhenFree<T>(
  StructuredKit kit,
  ObjectShape<T> shape, {
  required String prompt,
  int tries = 3,
}) async {
  for (var attempt = 1; ; attempt++) {
    try {
      return await kit.generate(shape, prompt: prompt);
    } on ModelApiException catch (error) {
      final busy = error.statusCode == 429 || error.statusCode == 503;
      if (!busy || attempt == tries) rethrow;
      final seconds = int.tryParse(error.headers['retry-after'] ?? '');
      await Future<void>.delayed(Duration(seconds: seconds ?? 2 * attempt));
    }
  }
}
