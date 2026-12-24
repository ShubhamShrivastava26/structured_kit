import 'package:structured_kit/structured_kit.dart';

/// A model that runs on this device.
abstract interface class LiveModel {
  /// A name to show to people.
  String get name;

  /// How much is downloaded the first time, such as "487 MB".
  String get downloadSize;

  /// Downloads the model if needed, and opens it.
  ///
  /// [onProgress] gets the percentage downloaded.
  Future<TextModel> load(void Function(int percent) onProgress);
}

/// What the live mode asks for.
const livePrompt =
    'Extract the details from this text. Copy names and sentences exactly as '
    'written.\n'
    '\n'
    'Masala Omelette\n'
    '\n'
    'Ready in 12 minutes. Difficulty: easy.\n'
    '\n'
    '1. Beat the eggs with salt and turmeric.\n'
    '2. Add the onion, tomato and green chilli.\n'
    '3. Fry on a medium flame until set.\n'
    '\n'
    'Note: Serve it with buttered toast.';
