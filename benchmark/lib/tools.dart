import 'dart:convert';

import 'package:json_repair_flutter/json_repair_flutter.dart' as json_repair;
import 'package:llm_schema/llm_schema.dart';
import 'package:partial_json/partial_json.dart' as partial_json;

import 'reply.dart';

/// Reads the JSON value in a reply, or throws.
typedef Tool = Object? Function(RecordedReply reply);

/// `jsonDecode` on the whole reply.
Object? raw(RecordedReply reply) => jsonDecode(reply.text);

/// `jsonDecode` on everything from the first `{` to the last `}`. This drops
/// code fences and surrounding text, and repairs nothing.
Object? extracted(RecordedReply reply) {
  final text = reply.text;
  final start = text.indexOf('{');
  final end = text.lastIndexOf('}');
  if (start < 0 || end < start) throw const FormatException('No object');
  return jsonDecode(text.substring(start, end + 1));
}

/// Other packages, by name and version, each called as its documentation says
/// for text from a model.
final Map<String, Tool> otherPackages = {
  'partial_json 0.2.0': (reply) {
    final parser = partial_json.PartialJsonParser(repair: true);
    reply.chunks.forEach(parser.add);
    return parser.close();
  },
  // Also closes a reply that was cut off.
  'partial_json 0.2.0, repairJson': (reply) =>
      jsonDecode(partial_json.repairJson(reply.text)),
  'llm_schema 0.1.0': (reply) => extractJson(reply.text),
  'json_repair_flutter 2.0.2': (reply) => json_repair.repairJson(reply.text),
};
