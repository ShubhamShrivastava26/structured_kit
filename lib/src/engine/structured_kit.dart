import 'dart:async';

import '../issue.dart';
import '../parse/json_parser.dart';
import '../repair.dart';
import '../shape/parse_result.dart';
import '../shape/shape.dart';
import 'prompt.dart';
import 'structured_event.dart';
import 'text_model.dart';

/// How the model is told which JSON to write. The schema is in the prompt in
/// every mode.
enum SchemaMode {
  /// Also uses the model's own schema mode if it has one.
  auto,

  /// Always uses the model's own schema mode.
  native,

  /// Uses only the prompt.
  prompt,
}

/// Asks a model for typed values.
final class StructuredKit {
  /// Creates a kit that asks [model].
  ///
  /// A rejected reply is retried up to [maxRetries] times, with a list of its
  /// problems. Throws an [ArgumentError] if [schemaMode] is
  /// [SchemaMode.native] and the model has no schema mode.
  StructuredKit(
    this.model, {
    this.schemaMode = SchemaMode.auto,
    this.maxRetries = 1,
    this.maxOutputTokens,
  }) {
    RangeError.checkNotNegative(maxRetries, 'maxRetries');
    if (maxOutputTokens case final limit? when limit < 1) {
      throw ArgumentError.value(limit, 'maxOutputTokens', 'must be 1 or more');
    }
    if (schemaMode == SchemaMode.native && !model.supportsSchema) {
      throw ArgumentError.value(
        schemaMode,
        'schemaMode',
        'the model has no schema mode',
      );
    }
  }

  /// The model that is asked.
  final TextModel model;

  /// How the model is told which JSON to write.
  final SchemaMode schemaMode;

  /// How many times a rejected reply is retried.
  final int maxRetries;

  /// The most tokens each reply may have, or null for the model's own limit.
  final int? maxOutputTokens;

  /// Asks for [prompt] and gives the value once it is complete.
  ///
  /// Throws a [StructuredOutputException] if every reply is rejected. Errors
  /// from the model, such as a lost connection, are thrown unchanged.
  Future<StructuredResult<T>> generate<T>(
    ObjectShape<T> shape, {
    required String prompt,
  }) async {
    await for (final event in stream(shape, prompt: prompt)) {
      switch (event) {
        case Done(:final result):
          return result;
        case Failed(:final error):
          throw error;
        case Filling() || Retrying():
      }
    }
    throw StateError('The stream ended without a result.');
  }

  /// Asks for [prompt] and gives the value as it fills in.
  ///
  /// The last event is [Done] or [Failed]. Errors from the model, such as a
  /// lost connection, end the stream unchanged. The model is asked when the
  /// stream is listened to, and cancelling stops the request.
  Stream<StructuredEvent<T>> stream<T>(
    ObjectShape<T> shape, {
    required String prompt,
  }) => _Run(this, shape, prompt)._events.stream;
}

/// One call to [StructuredKit.stream], with its retries.
///
/// This is a controller and not an `async*` function, because cancelling one
/// of those has no effect until the model sends something more.
final class _Run<T> {
  _Run(this._kit, this._shape, this._prompt) {
    _events = StreamController(
      onListen: () => _ask(buildPrompt(_prompt, _schema)),
      onPause: () => _reply?.pause(),
      onResume: () => _reply?.resume(),
      onCancel: () => _reply?.cancel(),
    );
  }

  final StructuredKit _kit;
  final ObjectShape<T> _shape;
  final String _prompt;
  late final Map<String, Object?> _schema = _shape.toJsonSchema();
  late final StreamController<StructuredEvent<T>> _events;

  final List<FailedAttempt> _failed = [];

  // The current attempt.
  StreamSubscription<ModelChunk>? _reply;
  JsonParser _parser = JsonParser();
  StringBuffer _text = StringBuffer();
  FinishReason _finishReason = FinishReason.other;

  void _ask(String message) {
    _parser = JsonParser();
    _text = StringBuffer();
    _finishReason = FinishReason.other;
    final useSchema = switch (_kit.schemaMode) {
      SchemaMode.auto => _kit.model.supportsSchema,
      SchemaMode.native => true,
      SchemaMode.prompt => false,
    };
    final request = ModelRequest(
      [ModelMessage(MessageRole.user, message)],
      schema: useSchema ? _schema : null,
      maxOutputTokens: _kit.maxOutputTokens,
    );
    try {
      _reply = _kit.model
          .generate(request)
          .listen(_read, onError: _stop, onDone: _finish, cancelOnError: true);
    } catch (error, trace) {
      _stop(error, trace);
    }
  }

  void _read(ModelChunk chunk) {
    switch (chunk) {
      case TextChunk(:final text):
        if (text.isEmpty) return;
        _text.write(text);
        _parser.add(text);
        _events.add(
          Filling(
            freezeFields(_shape, _parser.root),
            text: _text.toString(),
            repairs: List.unmodifiable(_parser.repairs),
          ),
        );
      case FinishChunk(:final reason):
        _finishReason = reason;
    }
  }

  void _finish() {
    _parser.close();
    final ParseResult<T> result;
    try {
      result = _finishReason == FinishReason.refused
          ? Rejected([
              const Issue(r'$', 'the model refused to answer'),
            ], repairs: _parser.repairs)
          : readReply(_shape, _parser);
    } catch (error, trace) {
      // The app's build function read a field that is not in the shape.
      return _stop(error, trace);
    }
    switch (result) {
      case Accepted(:final value, :final repairs):
        _end(
          Done(
            StructuredResult(
              value,
              text: _text.toString(),
              repairs: List.unmodifiable(repairs),
              attempts: _failed.length + 1,
            ),
          ),
        );
      case Rejected(:final issues, :final repairs):
        _reject([
          ...issues,
          if (_finishReason == FinishReason.cutOff)
            const Issue(r'$', 'the reply was cut off by the token limit'),
        ], repairs);
    }
  }

  void _reject(List<Issue> issues, List<Repair> repairs) {
    _failed.add(
      FailedAttempt(
        text: _text.toString(),
        repairs: List.unmodifiable(repairs),
        issues: List.unmodifiable(issues),
        finishReason: _finishReason,
      ),
    );
    // Asking again would be refused, or reach the same limit.
    final canRetry = switch (_finishReason) {
      FinishReason.complete || FinishReason.other => true,
      FinishReason.cutOff || FinishReason.refused => false,
    };
    if (canRetry && _failed.length <= _kit.maxRetries) {
      _events.add(Retrying(_failed.last.issues));
      _ask(buildRetryPrompt(_prompt, _schema, issues));
    } else {
      _end(Failed(StructuredOutputException(List.unmodifiable(_failed))));
    }
  }

  void _end(StructuredEvent<T> event) {
    _events
      ..add(event)
      ..close();
  }

  void _stop(Object error, StackTrace trace) {
    _events
      ..addError(error, trace)
      ..close();
  }
}
