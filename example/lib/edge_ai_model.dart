import 'dart:async';

import 'package:flutter_edge_ai/flutter_edge_ai.dart' as edge;
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart';
import 'package:structured_kit/structured_kit.dart';

import 'live_model.dart';

/// Runs a model on the phone with Flutter Edge AI.
///
/// This is the whole on-device adapter. Copy it into an app to use the package
/// with Flutter Edge AI.
final class EdgeAiModel implements TextModel {
  const EdgeAiModel(this._model);

  final edge.InferenceModel _model;

  @override
  bool get supportsSchema => _model.structuredOutputSupport.isSupported;

  // A controller and not an `async*` function, because cancelling one of those
  // has no effect until the model sends something more.
  @override
  Stream<ModelChunk> generate(ModelRequest request) {
    late final StreamController<ModelChunk> chunks;
    edge.InferenceModelSession? session;
    StreamSubscription<String>? reply;
    var cancelled = false;

    Future<void> finish(FinishReason reason) async {
      await session?.close();
      if (cancelled) return;
      chunks.add(FinishChunk(reason));
      await chunks.close();
    }

    Future<void> fail(Object error, StackTrace trace) async {
      // The kit checks the reply itself, so these are not errors here.
      switch (error) {
        case edge.IncompleteStructuredOutputException():
          return finish(FinishReason.cutOff);
        case edge.NonConformingStructuredOutputException():
          return finish(FinishReason.complete);
      }
      await session?.close();
      if (cancelled) return;
      chunks.addError(error, trace);
      await chunks.close();
    }

    Future<void> start() async {
      try {
        final opened = session = await _model.openSession(
          systemInstruction: _textOf(request, MessageRole.system),
          maxOutputTokens: request.maxOutputTokens,
          responseFormat: switch (request.schema) {
            final schema? => edge.ResponseFormat.jsonSchema(
              withoutNullTypes(schema),
            ),
            null => null,
          },
        );
        for (final message in request.messages) {
          if (message.role == MessageRole.system) continue;
          await opened.addQueryChunk(
            edge.Message(
              text: message.text,
              isUser: message.role == MessageRole.user,
            ),
          );
        }
        if (cancelled) return await opened.close();
        reply = opened.getResponseAsync().listen(
          (text) => chunks.add(TextChunk(text)),
          onError: fail,
          // Without a schema, the engine does not say why it stopped.
          onDone: () => finish(
            request.schema == null ? FinishReason.other : FinishReason.complete,
          ),
          cancelOnError: true,
        );
      } catch (error, trace) {
        await fail(error, trace);
      }
    }

    chunks = StreamController(
      onListen: start,
      onPause: () => reply?.pause(),
      onResume: () => reply?.resume(),
      onCancel: () async {
        cancelled = true;
        await reply?.cancel();
        await session?.close();
      },
    );
    return chunks.stream;
  }

  static String? _textOf(ModelRequest request, MessageRole role) {
    final texts = [
      for (final message in request.messages)
        if (message.role == role) message.text,
    ];
    return texts.isEmpty ? null : texts.join('\n');
  }
}

/// A copy of [schema] in which optional fields can be left out but not null.
///
/// Flutter Edge AI allows one type for each value. A reply without the field
/// means the same as one with null, so nothing is lost.
Map<String, Object?> withoutNullTypes(Map<String, Object?> schema) {
  final required = schema['required'];
  return {
    for (final MapEntry(:key, :value) in schema.entries)
      key: switch ((key, value)) {
        ('properties', final Map<String, Object?> fields) => {
          for (final MapEntry(key: name, value: field) in fields.entries)
            name: _field(
              field! as Map<String, Object?>,
              optional: required is! List || !required.contains(name),
            ),
        },
        ('items', final Map<String, Object?> items) => withoutNullTypes(items),
        _ => value,
      },
  };
}

Map<String, Object?> _field(
  Map<String, Object?> field, {
  required bool optional,
}) {
  final copy = withoutNullTypes(field);
  if (copy['type'] case [final String type, 'null'] when optional) {
    copy['type'] = type;
  }
  return copy;
}

/// The model named by `--dart-define=LIVE_MODEL=...`.
final class EdgeAiLiveModel implements LiveModel {
  EdgeAiLiveModel._(this.name, this._variant, this._bytes);

  /// Null if no model is named, or if this device cannot run it.
  static EdgeAiLiveModel? fromEnvironment() {
    const id = String.fromEnvironment('LIVE_MODEL');
    final model = LiteRtLmModels.byId(id);
    final variant = model?.variantFor();
    final size = variant?.file.sizeBytes;
    return model == null || variant == null || size == null
        ? null
        : EdgeAiLiveModel._(model.displayName, variant, size);
  }

  final LiteRtLmVariant _variant;
  final int _bytes;

  @override
  final String name;

  @override
  String get downloadSize => '${(_bytes / 1000000).round()} MB';

  Future<TextModel>? _loading;

  /// Who is told about the download: whoever asked last.
  void Function(int percent)? _onProgress;

  @override
  Future<TextModel> load(void Function(int percent) onProgress) async {
    _onProgress = onProgress;
    try {
      return await (_loading ??= _load());
    } catch (_) {
      _loading = null;
      rethrow;
    }
  }

  Future<TextModel> _load() async {
    await edge.FlutterEdgeAi.initialize(
      inferenceEngines: const [LiteRtLmEngine()],
    );
    await edge.FlutterEdgeAi.installModelFromCatalog(_variant)
        .withProgress((percent) => _onProgress?.call(percent))
        .install();
    return EdgeAiModel(
      await edge.FlutterEdgeAi.getActiveModel(
        defaults: _variant.runtimeDefaults,
      ),
    );
  }
}
