import '../../../../core/errors/app_error.dart';
import '../../../../core/errors/app_result.dart';
import '../../domain/entities/speak_attempt.dart';
import '../../domain/entities/speak_prompt.dart';
import '../../domain/repositories/speech_test_repository.dart';
import '../datasources/speech_recognition_data_source.dart';

class SpeechTestRepositoryImpl implements SpeechTestRepository {
  const SpeechTestRepositoryImpl({
    required this.recorderService,
    required this.recognitionService,
  });

  final SpeechRecorderService recorderService;
  final SpeechRecognitionService recognitionService;

  @override
  Stream<double> get audioLevel => recorderService.audioLevel;

  @override
  Stream<String> get liveTranscript => recorderService.liveTranscript;

  @override
  Future<AppResult<SpeakAttempt>> captureAttempt({
    required SpeakPrompt prompt,
    required bool wasRetried,
    required String localeTag,
  }) async {
    try {
      final RecorderAudioSample sample = await recorderService.record(
        maxDurationSeconds: prompt.maxDurationSeconds,
        localeTag: localeTag,
      );
      final SpeechRecognitionResult recognition = await recognitionService.transcribe(
        audioPath: sample.audioPath,
        localeTag: localeTag,
      );

      if (recognition.transcript.trim().isEmpty) {
        return const Failure<SpeakAttempt>(
          AppError(message: 'No speech captured', code: 'speech_empty'),
        );
      }

      return Success<SpeakAttempt>(
        SpeakAttempt(
          promptId: prompt.id,
          audioPath: sample.audioPath,
          transcript: recognition.transcript,
          startedAt: sample.startedAt,
          endedAt: sample.endedAt,
          latencyMs: sample.latencyMs,
          durationMs: sample.durationMs,
          wasRetried: wasRetried,
          onsetLatencyMs: sample.onsetLatencyMs,
          pauseCount: sample.pauseCount,
          meanPauseMs: sample.meanPauseMs,
          maxPauseMs: sample.maxPauseMs,
          pauseRatio: sample.pauseRatio,
          speechRateWpm: sample.speechRateWpm,
          speechRate: sample.speechRate,
          articulationRateWpm: sample.articulationRateWpm,
          qualityStatus: sample.qualityStatus,
          qualityFlags: sample.qualityFlags,
          rmsEnergy: sample.rmsEnergy,
          speechDurationMs: sample.speechDurationMs,
          totalDurationMs: sample.totalDurationMs,
          silenceRatio: sample.silenceRatio,
          firstSpeechFrame: sample.firstSpeechFrame,
          lastSpeechFrame: sample.lastSpeechFrame,
          speechWindowDurationMs: sample.speechWindowDurationMs,
          recognitionConfidence: recognition.confidence,
        ),
      );
    } catch (_) {
      return const Failure<SpeakAttempt>(
        AppError(message: 'Speech capture failed', code: 'speech_capture_failed'),
      );
    }
  }

  @override
  Future<void> cancelActiveCapture() async {
    await recorderService.stopActiveCapture();
  }
}
