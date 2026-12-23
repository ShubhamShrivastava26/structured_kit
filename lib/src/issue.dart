/// A problem that stops a reply from becoming a typed value.
final class Issue {
  /// Creates an issue at [path] described by [message].
  const Issue(this.path, this.message);

  /// Where the problem is, such as `$.minutes`. The whole reply is `$`.
  final String path;

  /// What is wrong, in words a person or a model can act on.
  final String message;

  @override
  String toString() => '$path: $message';
}
