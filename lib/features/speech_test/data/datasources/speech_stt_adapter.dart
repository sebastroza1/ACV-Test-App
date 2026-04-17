import 'dart:async';

import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

abstract class SpeechSttAdapter {
  Future<bool> initialize({required void Function(String status) onStatus, required void Function(String errorMsg) onError});

  Future<void> startListening({
    required String localeTag,
    required int maxDurationSeconds,
    required void Function(SpeechRecognitionResult result) onResult,
    required void Function(double level) onSoundLevel,
  });

  Future<void> stopListening();

  bool get isListening;
}

class SpeechToTextAdapter implements SpeechSttAdapter {
  SpeechToTextAdapter({SpeechToText? speech}) : _speech = speech ?? SpeechToText();

  final SpeechToText _speech;

  @override
  bool get isListening => _speech.isListening;

  @override
  Future<bool> initialize({required void Function(String status) onStatus, required void Function(String errorMsg) onError}) {
    return _speech.initialize(
      onStatus: onStatus,
      onError: (SpeechRecognitionError error) => onError(error.errorMsg),
    );
  }

  @override
  Future<void> startListening({
    required String localeTag,
    required int maxDurationSeconds,
    required void Function(SpeechRecognitionResult result) onResult,
    required void Function(double level) onSoundLevel,
  }) {
    return _speech.listen(
      localeId: localeTag,
      listenMode: ListenMode.dictation,
      partialResults: true,
      cancelOnError: true,
      pauseFor: const Duration(seconds: 2),
      listenFor: Duration(seconds: maxDurationSeconds.clamp(2, 12)),
      onResult: onResult,
      onSoundLevelChange: onSoundLevel,
    );
  }

  @override
  Future<void> stopListening() => _speech.stop();
}
