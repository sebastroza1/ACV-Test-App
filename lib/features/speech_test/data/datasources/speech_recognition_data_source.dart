import 'dart:async';
import 'dart:math';

import 'audio_feature_extractor.dart';
import 'speak_capture_service.dart';
import 'speech_stt_adapter.dart';

class RecorderAudioSample {
  const RecorderAudioSample({
    required this.audioPath,
    required this.startedAt,
    required this.endedAt,
    required this.latencyMs,
    required this.durationMs,
    required this.onsetLatencyMs,
    required this.pauseCount,
    required this.meanPauseMs,
    required this.maxPauseMs,
    required this.pauseRatio,
    required this.speechRateWpm,
    required this.speechRate,
    required this.articulationRateWpm,
    required this.qualityStatus,
    required this.qualityFlags,
    required this.rmsEnergy,
    required this.speechDurationMs,
    required this.totalDurationMs,
    required this.silenceRatio,
    required this.firstSpeechFrame,
    required this.lastSpeechFrame,
    required this.speechWindowDurationMs,
  });

  final String? audioPath;
  final DateTime startedAt;
  final DateTime endedAt;
  final int latencyMs;
  final int durationMs;
  final int onsetLatencyMs;
  final int pauseCount;
  final double meanPauseMs;
  final int maxPauseMs;
  final double pauseRatio;
  final double speechRateWpm;
  final double speechRate;
  final double? articulationRateWpm;
  final String qualityStatus;
  final List<String> qualityFlags;
  final double rmsEnergy;
  final int speechDurationMs;
  final int totalDurationMs;
  final double silenceRatio;
  final int firstSpeechFrame;
  final int lastSpeechFrame;
  final int speechWindowDurationMs;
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
  Stream<String> get liveTranscript;

  Future<RecorderAudioSample> record({required int maxDurationSeconds, required String localeTag});
  Future<void> stopActiveCapture();
}

abstract class SpeechRecognitionService {
  Future<SpeechRecognitionResult> transcribe({String? audioPath, required String localeTag});
}

class MockSpeechRecorderService implements SpeechRecorderService {
  final StreamController<double> _audioLevelController = StreamController<double>.broadcast();
  final StreamController<String> _liveTranscriptController = StreamController<String>.broadcast();

  @override
  Stream<double> get audioLevel => _audioLevelController.stream;

  @override
  Stream<String> get liveTranscript => _liveTranscriptController.stream;

  @override
  Future<RecorderAudioSample> record({required int maxDurationSeconds, required String localeTag}) async {
    final DateTime start = DateTime.now();
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final DateTime end = DateTime.now();
    _audioLevelController.add(0);
    _liveTranscriptController.add('');
    return RecorderAudioSample(
      audioPath: null,
      startedAt: start,
      endedAt: end,
      latencyMs: 0,
      durationMs: end.difference(start).inMilliseconds,
      onsetLatencyMs: 0,
      pauseCount: 0,
      meanPauseMs: 0,
      maxPauseMs: 0,
      pauseRatio: 1,
      speechRateWpm: 0,
      speechRate: 0,
      articulationRateWpm: null,
      qualityStatus: 'quality_failed',
      qualityFlags: const <String>['speech_empty'],
      rmsEnergy: 0,
      speechDurationMs: 0,
      totalDurationMs: end.difference(start).inMilliseconds,
      silenceRatio: 1,
      firstSpeechFrame: -1,
      lastSpeechFrame: -1,
      speechWindowDurationMs: 0,
    );
  }

  @override
  Future<void> stopActiveCapture() async {}
}

class MockSpeechRecognitionService implements SpeechRecognitionService {
  @override
  Future<SpeechRecognitionResult> transcribe({String? audioPath, required String localeTag}) async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    return const SpeechRecognitionResult(
      transcript: '',
      confidence: null,
    );
  }
}

class SpeechToTextSpeechRecorderService implements SpeechRecorderService {
  SpeechToTextSpeechRecorderService(
    this._captureBuffer, {
    SpeechSttAdapter? sttAdapter,
    SpeakCaptureService? captureService,
    AudioFeatureExtractor? featureExtractor,
  }) : _sttAdapter = sttAdapter ?? SpeechToTextAdapter(),
       _captureService = captureService ?? const SpeakCaptureService(),
       _featureExtractor = featureExtractor ?? const AudioFeatureExtractor();

  final LiveSpeechCaptureBuffer _captureBuffer;
  final SpeechSttAdapter _sttAdapter;
  final SpeakCaptureService _captureService;
  final AudioFeatureExtractor _featureExtractor;

  final StreamController<double> _audioLevelController = StreamController<double>.broadcast();
  final StreamController<String> _liveTranscriptController = StreamController<String>.broadcast();

  double _maxObservedLevel = 1;

  @override
  Stream<double> get audioLevel => _audioLevelController.stream;

  @override
  Stream<String> get liveTranscript => _liveTranscriptController.stream;

  @override
  Future<void> stopActiveCapture() async {
    if (_sttAdapter.isListening) {
      await _sttAdapter.stopListening();
    }
  }

  @override
  Future<RecorderAudioSample> record({required int maxDurationSeconds, required String localeTag}) async {
    final DateTime startedAt = DateTime.now();
    _liveTranscriptController.add('');
    final Completer<void> doneCompleter = Completer<void>();

    DateTime? firstSpeechAt;
    DateTime? lastSpeechEventAt;
    String transcript = '';
    double? confidence;

    final List<double> rawAudioLevels = <double>[];
    final List<double> speechLevels = <double>[];
    final List<int> pauseDurationsMs = <int>[];

    void finishIfNeeded() {
      if (!doneCompleter.isCompleted) {
        doneCompleter.complete();
      }
    }

    final bool available = await _sttAdapter.initialize(
      onStatus: (String status) {
        if (status == 'done' || status == 'notListening') {
          finishIfNeeded();
        }
      },
      onError: (_) => finishIfNeeded(),
    );

    if (!available) {
      throw StateError('speech_to_text_unavailable');
    }

    await _sttAdapter.startListening(
      localeTag: _normalizedLocale(localeTag),
      maxDurationSeconds: maxDurationSeconds,
      onResult: (result) {
        transcript = result.recognizedWords.trim();
        _liveTranscriptController.add(transcript);
        if (result.hasConfidenceRating) {
          confidence = result.confidence;
        }

        final DateTime now = DateTime.now();
        if (transcript.isNotEmpty && firstSpeechAt == null) {
          firstSpeechAt = now;
        }
        if (transcript.isNotEmpty && lastSpeechEventAt != null) {
          final int gapMs = now.difference(lastSpeechEventAt!).inMilliseconds;
          pauseDurationsMs.add(gapMs);
        }
        if (transcript.isNotEmpty) {
          lastSpeechEventAt = now;
        }
      },
      onSoundLevel: (double rawLevel) {
        _maxObservedLevel = max(_maxObservedLevel, rawLevel < 0 ? 0 : rawLevel);
        final double normalizedLevel = _captureService.normalizeLevel(rawLevel: rawLevel, maxObservedLevel: _maxObservedLevel);
        rawAudioLevels.add(normalizedLevel);
        if (normalizedLevel > 0.06) {
          speechLevels.add(normalizedLevel);
        }
        _audioLevelController.add(normalizedLevel);
      },
    );

    await doneCompleter.future.timeout(
      Duration(seconds: maxDurationSeconds.clamp(2, 12) + 2),
      onTimeout: () async {
        await _sttAdapter.stopListening();
      },
    );

    if (_sttAdapter.isListening) {
      await _sttAdapter.stopListening();
    }

    final DateTime endedAt = DateTime.now();
    _audioLevelController.add(0);
    _liveTranscriptController.add(transcript);

    _captureBuffer.save(
      SpeechRecognitionResult(
        transcript: transcript,
        confidence: confidence,
      ),
    );

    final int durationMs = endedAt.difference(startedAt).inMilliseconds;

    final CaptureQualityGateResult quality = _captureService.evaluateQuality(
      SpeakCaptureMetrics(
        rawAudioLevels: rawAudioLevels,
        speechLevels: speechLevels,
        startedAt: startedAt,
        endedAt: endedAt,
        firstSpeechAt: firstSpeechAt,
        pauseDurationsMs: pauseDurationsMs,
        transcript: transcript,
      ),
    );

    final int words = transcript.split(RegExp(r'\s+')).where((String token) => token.isNotEmpty).length;
    final AudioFeatures features = await _featureExtractor.extract(
      audioPath: null,
      fallbackTotalDurationMs: durationMs,
      wordCount: words,
      fallbackLevels: rawAudioLevels,
    );

    return RecorderAudioSample(
      audioPath: null,
      startedAt: startedAt,
      endedAt: endedAt,
      latencyMs: quality.metrics.onsetLatencyMs,
      durationMs: durationMs,
      onsetLatencyMs: quality.metrics.onsetLatencyMs,
      pauseCount: quality.metrics.pauseCount,
      meanPauseMs: quality.metrics.meanPauseMs,
      maxPauseMs: quality.metrics.maxPauseMs,
      pauseRatio: quality.metrics.pauseRatio,
      speechRateWpm: quality.metrics.speechRateWpm,
      speechRate: quality.metrics.speechRateWpm / 60,
      articulationRateWpm: quality.metrics.articulationRateWpm,
      qualityStatus: quality.status,
      qualityFlags: quality.flags,
      rmsEnergy: features.rmsEnergy,
      speechDurationMs: quality.metrics.voicedDurationMs,
      totalDurationMs: quality.metrics.totalDurationMs,
      silenceRatio: 1.0 - (quality.metrics.voicedDurationMs / (quality.metrics.totalDurationMs <= 0 ? 1 : quality.metrics.totalDurationMs)).clamp(0, 1).toDouble(),
      firstSpeechFrame: quality.metrics.firstSpeechFrame,
      lastSpeechFrame: quality.metrics.lastSpeechFrame,
      speechWindowDurationMs: quality.metrics.speechWindowDurationMs,
    );
  }

  String _normalizedLocale(String localeTag) {
    if (localeTag == 'en-US') {
      return 'en-US';
    }
    return 'es-CL';
  }
}

class SpeechToTextRecognitionService implements SpeechRecognitionService {
  const SpeechToTextRecognitionService(this._captureBuffer);

  final LiveSpeechCaptureBuffer _captureBuffer;

  @override
  Future<SpeechRecognitionResult> transcribe({String? audioPath, required String localeTag}) async {
    final SpeechRecognitionResult? result = _captureBuffer.take();
    return result ?? const SpeechRecognitionResult(transcript: '', confidence: null);
  }
}
