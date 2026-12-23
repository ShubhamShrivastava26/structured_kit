import '../engine/text_model.dart';
import 'saved_reply.dart';

/// A model that plays saved replies, one for each request.
///
/// To test a retry, give it a bad reply followed by a good one.
final class ReplayModel implements TextModel {
  /// Creates a model that plays [replies] in order.
  ///
  /// It waits for [delay] before each piece of text.
  ReplayModel(
    Iterable<SavedReply> replies, {
    this.supportsSchema = false,
    this.delay = Duration.zero,
  }) : _replies = List.of(replies);

  final List<SavedReply> _replies;

  /// How long to wait before each piece of text.
  final Duration delay;

  @override
  final bool supportsSchema;

  /// Every request so far, for a test to look at.
  final List<ModelRequest> requests = [];

  /// Plays the next reply. Throws a [StateError] if there are none left.
  @override
  Stream<ModelChunk> generate(ModelRequest request) {
    requests.add(request);
    if (requests.length > _replies.length) {
      throw StateError(
        'ReplayModel got request ${requests.length} but has only '
        '${_replies.length} replies.',
      );
    }
    return _play(_replies[requests.length - 1]);
  }

  Stream<ModelChunk> _play(SavedReply reply) async* {
    for (final chunk in reply.chunks) {
      if (delay > Duration.zero) await Future<void>.delayed(delay);
      yield TextChunk(chunk);
    }
    yield FinishChunk(reply.finishReason);
  }
}
