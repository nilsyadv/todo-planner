import 'package:speech_to_text/speech_to_text.dart';

/// Dictation. A seam so tests need no microphone.
abstract interface class SpeechInput {
  /// Starts listening. Returns false when speech recognition is not
  /// available or the microphone permission was refused.
  ///
  /// [onText] gets the best transcript so far (partial results included);
  /// [onDone] fires when listening ends, by silence, by [stop] or on error.
  Future<bool> start({
    required void Function(String text, bool isFinal) onText,
    required void Function() onDone,
  });

  Future<void> stop();
}

class SpeechToTextInput implements SpeechInput {
  SpeechToTextInput({SpeechToText? speech})
    : _speech = speech ?? SpeechToText();

  final SpeechToText _speech;
  void Function()? _onDone;

  @override
  Future<bool> start({
    required void Function(String text, bool isFinal) onText,
    required void Function() onDone,
  }) async {
    _onDone = onDone;
    // initialize() asks for the microphone permission the first time.
    final ok = await _speech.initialize(
      onStatus: (status) {
        if (status == 'done' || status == 'notListening') _onDone?.call();
      },
      onError: (_) => _onDone?.call(),
    );
    if (!ok) return false;

    await _speech.listen(
      onResult: (r) => onText(r.recognizedWords, r.finalResult),
      listenOptions: SpeechListenOptions(
        listenMode: ListenMode.dictation,
        partialResults: true,
        pauseFor: const Duration(seconds: 4),
        listenFor: const Duration(minutes: 2),
      ),
    );
    return true;
  }

  @override
  Future<void> stop() async {
    _onDone = null;
    await _speech.stop();
  }
}
