import 'dart:async';
import 'dart:math';

import 'package:speech_to_text/speech_to_text.dart';

class RecorderAudioSample {
  const RecorderAudioSample({
    required this.audioPath,
    required this.startedAt,
    required this.endedAt,
    required this.latencyMs,
    required this.durationMs,
  });

  final String? audioPath;
  final DateTime startedAt;
  final DateTime endedAt;
  final int latencyMs;
  final int durationMs;
}

class SpeechRecognitionResult {
  const SpeechRecognitionResult({
    required this.transcript,
    this.confidence,
  });

  final String transcript;
  final double? confidence;
}

class LiveSpeechCaptureBuffer {
  SpeechRecognitionResult? _latest;

  void save(SpeechRecognitionResult result) {
    _latest = result;
  }

  SpeechRecognitionResult? take() {
    final SpeechRecognitionResult? value = _latest;
    _latest = null;
    return value;
  }
}

abstract class SpeechRecorderService {
  Stream<double> get audioLevel;

  Future<RecorderAudioSample> record({required int maxDurationSeconds, required String localeTag});
}

abstract class SpeechRecognitionService {
  Future<SpeechRecognitionResult> transcribe({String? audioPath, required String localeTag});
}

class MockSpeechRecorderService implements SpeechRecorderService {
  final StreamController<double> _audioLevelController = StreamController<double>.broadcast();

  @override
  Stream<double> get audioLevel => _audioLevelController.stream;

  @override
  Future<RecorderAudioSample> record({required int maxDurationSeconds, required String localeTag}) async {
    final DateTime start = DateTime.now();
    await Future<void>.delayed(const Duration(milliseconds: 700));
    _audioLevelController.add(0);
    final DateTime end = DateTime.now();
    return RecorderAudioSample(
      audioPath: '/tmp/speak_${start.millisecondsSinceEpoch}.wav',
      startedAt: start,
      endedAt: end,
      latencyMs: 500,
      durationMs: min(maxDurationSeconds * 1000, 3200),
    );
  }
}

class MockSpeechRecognitionService implements SpeechRecognitionService {
  @override
  Future<SpeechRecognitionResult> transcribe({String? audioPath, required String localeTag}) async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    return SpeechRecognitionResult(
      transcript: localeTag == 'en-US' ? 'the sky is blue' : 'el cielo es azul',
      confidence: 0.86,
    );
  }
}

class SpeechToTextSpeechRecorderService implements SpeechRecorderService {
  SpeechToTextSpeechRecorderService(this._captureBuffer) : _speechToText = SpeechToText();

  final LiveSpeechCaptureBuffer _captureBuffer;
  final SpeechToText _speechToText;
  final StreamController<double> _audioLevelController = StreamController<double>.broadcast();

  double _maxObservedLevel = 1;

  @override
  Stream<double> get audioLevel => _audioLevelController.stream;

  @override
  Future<RecorderAudioSample> record({required int maxDurationSeconds, required String localeTag}) async {
    final DateTime startedAt = DateTime.now();
    DateTime? firstResultAt;
    String transcript = '';
    double? confidence;

    final bool available = await _speechToText.initialize();
    if (!available) {
      throw StateError('speech_to_text_unavailable');
    }

    final Completer<void> doneCompleter = Completer<void>();

    void completeIfNeeded() {
      if (!doneCompleter.isCompleted) {
        doneCompleter.complete();
      }
    }

    await _speechToText.listen(
      localeId: localeTag,
      listenMode: ListenMode.dictation,
      partialResults: true,
      cancelOnError: true,
      pauseFor: const Duration(seconds: 2),
      listenFor: Duration(seconds: maxDurationSeconds.clamp(2, 12)),
      onResult: (result) {
        transcript = result.recognizedWords;
        confidence = result.hasConfidenceRating ? result.confidence : confidence;
        if (firstResultAt == null && transcript.trim().isNotEmpty) {
          firstResultAt = DateTime.now();
        }
      },
      onSoundLevelChange: (double level) {
        final double normalized = _normalizeAudioLevel(level);
        _audioLevelController.add(normalized);
      },
    );

    _speechToText.statusListener = (String status) {
      if (status == 'done' || status == 'notListening') {
        completeIfNeeded();
      }
    };

    _speechToText.errorListener = (_) {
      completeIfNeeded();
    };

    await doneCompleter.future.timeout(
      Duration(seconds: maxDurationSeconds.clamp(2, 12) + 2),
      onTimeout: () async {
        await _speechToText.stop();
      },
    );

    if (_speechToText.isListening) {
      await _speechToText.stop();
    }

    _audioLevelController.add(0);

    final DateTime endedAt = DateTime.now();
    _captureBuffer.save(
      SpeechRecognitionResult(
        transcript: transcript.trim(),
        confidence: confidence,
      ),
    );

    return RecorderAudioSample(
      audioPath: null,
      startedAt: startedAt,
      endedAt: endedAt,
      latencyMs: firstResultAt == null ? endedAt.difference(startedAt).inMilliseconds : firstResultAt!.difference(startedAt).inMilliseconds,
      durationMs: endedAt.difference(startedAt).inMilliseconds,
    );
  }

  double _normalizeAudioLevel(double rawLevel) {
    final double positiveLevel = rawLevel < 0 ? 0 : rawLevel;
    _maxObservedLevel = max(_maxObservedLevel, positiveLevel);
    final double normalized = positiveLevel / (_maxObservedLevel <= 0 ? 1 : _maxObservedLevel);
    return normalized.clamp(0, 1).toDouble();
  }
}

class SpeechToTextRecognitionService implements SpeechRecognitionService {
  const SpeechToTextRecognitionService(this._captureBuffer);

  final LiveSpeechCaptureBuffer _captureBuffer;

  @override
  Future<SpeechRecognitionResult> transcribe({String? audioPath, required String localeTag}) async {
    final SpeechRecognitionResult? result = _captureBuffer.take();
    if (result == null) {
      return const SpeechRecognitionResult(transcript: '', confidence: 0);
    }
    return result;
  }
}
