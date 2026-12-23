import 'dart:convert';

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
