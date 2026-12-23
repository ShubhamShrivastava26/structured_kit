/// A mistake with one clear meaning, which the parser fixes and reports.
enum RepairRule {
  /// A Markdown code fence around the object was skipped.
  codeFence('code fence'),

  /// Text before or after the object was skipped.
  surroundingText('text around the object'),

  /// A model's thinking, inside `<think>` or `<thinking>` tags, was skipped.
  thinkingTags('thinking tags'),

  /// A comma after the last item was dropped.
  trailingComma('trailing comma'),

  /// A `//`, `#` or `/* */` comment was skipped.
  comment('comment'),

  /// A key or value in single quotes was read as a string.
  singleQuotes('single quotes'),

  /// A key or value in curly quotes was read as a string.
  curlyQuotes('curly quotes'),

  /// A key without quotes was read as a string.
  unquotedKey('unquoted key'),

  /// `True`, `False` or `None` was read as `true`, `false` or `null`.
  pythonLiteral('Python literal'),

  /// A line break inside a string was kept, as if it had been escaped.
  rawLineBreak('raw line break');

  const RepairRule(this.label);

  /// A short name to show to people.
  final String label;
}

/// One change made while reading a reply, and where it was made.
final class Repair {
  /// Creates a report that [rule] was used at [path].
  const Repair(this.rule, this.path, {required this.start, required this.end});

  /// What was fixed.
  final RepairRule rule;

  /// The value it happened in, such as `$.steps[1]`. The whole reply is `$`.
  final String path;

  /// Where the repaired text starts in the reply.
  final int start;

  /// Where the repaired text ends in the reply, just after its last character.
  final int end;

  @override
  String toString() => '$path: ${rule.label}';
}
