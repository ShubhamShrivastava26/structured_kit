import 'dart:convert';
import 'dart:io';

/// How the model was asked for JSON.
enum Mode {
  /// The schema is only in the prompt.
  prompt,

  /// The schema is in the prompt and also enforced by the runtime.
  schema,
}

/// One recorded reply, with everything needed to understand how it was made.
final class RecordedReply {
  const RecordedReply(this.json);

  factory RecordedReply.read(File file) => RecordedReply(
    jsonDecode(file.readAsStringSync()) as Map<String, Object?>,
  );

  final Map<String, Object?> json;

  String get promptId => json['prompt_id']! as String;
  String get model => json['model']! as String;
  Mode get mode => Mode.values.byName(json['mode']! as String);
  String get finishReason => json['finish_reason']! as String;
  List<String> get chunks => (json['chunks']! as List<Object?>).cast();
  String get text => chunks.join();
  String get schemaName => json['schema']! as String;
  String get id => '$model ${mode.name} $promptId';

  /// What was sent to the model.
  String get message {
    final messages = json['messages']! as List<Object?>;
    return (messages.single! as Map<String, Object?>)['content']! as String;
  }

  /// Writes the whole file or nothing, so a stopped run leaves no half file.
  void write(File file) {
    file.parent.createSync(recursive: true);
    File('${file.path}.tmp')
      ..writeAsStringSync(
        '${const JsonEncoder.withIndent(' ').convert(json)}\n',
      )
      ..renameSync(file.path);
  }
}

/// Every saved reply under [folder], in a stable order.
List<RecordedReply> readReplies(Directory folder) {
  final files = [
    for (final entry in folder.listSync(recursive: true))
      if (entry is File && entry.path.endsWith('.json')) entry,
  ]..sort((a, b) => a.path.compareTo(b.path));
  return files.map(RecordedReply.read).toList();
}
