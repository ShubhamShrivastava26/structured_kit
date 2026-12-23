import 'package:structured_kit/src/parse/json_parser.dart';

/// Parses [text] as one chunk.
JsonParser parseWhole(String text) => JsonParser()
  ..add(text)
  ..close();

/// Everything a parse produced, as text that can be compared.
String describe(JsonParser parser) => [
  parser.root?.value,
  for (final r in parser.repairs) '$r ${r.start}-${r.end}',
  '${parser.issue} ${parser.issue?.offset}',
].join('\n');
