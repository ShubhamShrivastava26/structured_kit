import '../issue.dart';
import '../repair.dart';
import '../shape/shape.dart';
import 'text_model.dart';

/// Something that happened while a reply was streaming.
///
/// There is a [Filling] for each piece of text, and a [Retrying] before each
/// retry. The last event is [Done] or [Failed].
sealed class StructuredEvent<T> {
  const StructuredEvent();
}

/// More of the reply arrived.
final class Filling<T> extends StructuredEvent<T> {
  /// Creates an event with the reply so far.
  const Filling(this.fields, {required this.text, required this.repairs});

  /// The typed fields so far.
  final PartialFields fields;

  /// The raw text of this attempt so far.
  final String text;

  /// The changes made in this attempt so far. Their positions are in [text].
  final List<Repair> repairs;
}

/// The reply was rejected, and the model is being asked again. The fields
/// start empty.
final class Retrying<T> extends StructuredEvent<T> {
  /// Creates an event with the reasons for the retry.
  const Retrying(this.issues);

  /// What was wrong with the reply.
  final List<Issue> issues;
}

/// A reply passed every check.
final class Done<T> extends StructuredEvent<T> {
  /// Creates an event with the final [result].
  const Done(this.result);

  /// The typed value, and how it was reached.
  final StructuredResult<T> result;
}

/// No reply passed, and there will be no more retries.
final class Failed<T> extends StructuredEvent<T> {
  /// Creates an event with the final [error].
  const Failed(this.error);

  /// Every attempt, and what was wrong with it.
  final StructuredOutputException error;
}

/// A typed value, and how it was reached.
final class StructuredResult<T> {
  /// Creates a result.
  const StructuredResult(
    this.value, {
    required this.text,
    required this.repairs,
    required this.attempts,
  });

  /// The typed value.
  final T value;

  /// The raw reply it was read from.
  final String text;

  /// The changes made to read it. Their positions are in [text].
  final List<Repair> repairs;

  /// How many replies were needed: 1 if there was no retry.
  final int attempts;
}

/// One reply that was rejected.
final class FailedAttempt {
  /// Creates a record of a rejected reply.
  const FailedAttempt({
    required this.text,
    required this.repairs,
    required this.issues,
    required this.finishReason,
  });

  /// The raw reply.
  final String text;

  /// The changes made to it. Their positions are in [text].
  final List<Repair> repairs;

  /// What was wrong. Never empty.
  final List<Issue> issues;

  /// Why the model stopped.
  final FinishReason finishReason;
}

/// Every reply was rejected.
final class StructuredOutputException implements Exception {
  /// Creates an exception from the [attempts], first one first.
  const StructuredOutputException(this.attempts);

  /// Every rejected reply, in order. Never empty.
  final List<FailedAttempt> attempts;

  @override
  String toString() {
    final count = attempts.length;
    return [
      'StructuredOutputException: no valid reply after $count '
          '${count == 1 ? 'attempt' : 'attempts'}. The last one had:',
      for (final issue in attempts.last.issues) '- $issue',
    ].join('\n');
  }
}
