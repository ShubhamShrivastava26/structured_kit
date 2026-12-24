import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:structured_kit/testing.dart';

/// Real replies from the benchmark, saved in `assets/replies`.
enum SampleKind { clean, broken, retry }

/// One prompt and the replies a model gave to it.
final class Sample {
  const Sample({required this.prompt, required this.replies});

  factory Sample.fromJson(Map<String, Object?> json) => Sample(
    prompt: json['prompt']! as String,
    replies: [
      for (final reply in json['replies']! as List<Object?>)
        SavedReply.fromJson(reply! as Map<String, Object?>),
    ],
  );

  final String prompt;

  /// The first reply, and then the retry if there was one.
  final List<SavedReply> replies;
}

/// Reads the sample of [kind] from the app's assets.
Future<Sample> loadSample(SampleKind kind) async {
  final text = await rootBundle.loadString('assets/replies/${kind.name}.json');
  return Sample.fromJson(jsonDecode(text) as Map<String, Object?>);
}
