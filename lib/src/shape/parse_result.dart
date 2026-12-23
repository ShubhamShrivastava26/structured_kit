import '../issue.dart';
import '../repair.dart';

/// What came of reading a reply: [Accepted] or [Rejected].
sealed class ParseResult<T> {
  const ParseResult(this.repairs);

  /// Every change made while reading the reply.
  final List<Repair> repairs;
}

/// The reply was read and passed every check.
final class Accepted<T> extends ParseResult<T> {
  /// Creates a result holding [value].
  const Accepted(this.value, {List<Repair> repairs = const []})
    : super(repairs);

  /// The typed value.
  final T value;
}

/// The reply could not be used.
final class Rejected<T> extends ParseResult<T> {
  /// Creates a result listing what was wrong.
  const Rejected(this.issues, {List<Repair> repairs = const []})
    : super(repairs);

  /// Everything that was wrong. Never empty.
  final List<Issue> issues;
}
