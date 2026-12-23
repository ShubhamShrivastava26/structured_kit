import 'dart:convert';

import '../issue.dart';

/// The message sent to the model for [prompt], asking for [schema].
///
/// The benchmark's saved replies were recorded with this exact text. Changing
/// it means recording them again.
String buildPrompt(String prompt, Map<String, Object?> schema) =>
    '$prompt\n'
    '\n'
    'Reply with one JSON object that matches this JSON Schema. '
    'Reply with the JSON object only.\n'
    '${jsonEncode(schema)}';

/// The message sent after a reply with [issues] was rejected.
///
/// It leaves out the rejected reply and lists only the first few problems,
/// because small models have little room. Changing it means recording the
/// benchmark's retries again.
String buildRetryPrompt(
  String prompt,
  Map<String, Object?> schema,
  List<Issue> issues,
) {
  const most = 5;
  return [
    buildPrompt(prompt, schema),
    '',
    'An earlier reply was rejected because of these problems:',
    for (final issue in issues.take(most)) '- $issue',
    if (issues.length > most) '- and ${issues.length - most} more',
    'Write a new reply without them.',
  ].join('\n');
}
