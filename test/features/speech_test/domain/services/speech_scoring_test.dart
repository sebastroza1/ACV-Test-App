import 'package:acv_test_app/features/speech_test/domain/entities/speak_attempt.dart';
import 'package:acv_test_app/features/speech_test/domain/entities/speak_evaluation.dart';
import 'package:acv_test_app/features/speech_test/domain/entities/speak_prompt.dart';
import 'package:acv_test_app/features/speech_test/domain/entities/speak_result_model.dart';
import 'package:acv_test_app/features/speech_test/domain/services/speech_scoring.dart';
import 'package:acv_test_app/features/speech_test/domain/services/speak_vad.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SpeechScoring', () {
    const SpeechScoring scoring = SpeechScoring();
    final List<SpeakPrompt> prompts = <SpeakPrompt>[
      const SpeakPrompt(
        id: 'phrase_1',
        type: SpeakPromptType.phrase,
        visibleText: 'speak_phrase_visible_1',
        expectedAnswer: 'Mi voz es clara hoy',
        questionPromptKey: 'speak_prompt_repeat_phrase',
        maxDurationSeconds: 6,
        allowRetry: true,
      ),
      const SpeakPrompt(
        id: 'question_first_name',
        type: SpeakPromptType.personalQuestion,
        visibleText: 'speak_question_first_name',
        expectedAnswer: 'John',
        questionPromptKey: 'speak_prompt_personal_question',
        maxDurationSeconds: 6,
        allowRetry: true,
      ),
    ];

    test('marks no speech as high risk when audio is otherwise valid', () {
      final SpeakResultModel result = scoring.build(
        evaluations: const <SpeakEvaluation>[
          SpeakEvaluation(
            promptId: 'phrase_1',
            transcriptSimilarity: 0,
            responseMatched: false,
            fluencyPenalty: 1,
            intelligibilityPenalty: 1,
            flags: <String>['missing_response'],
            wordsAccuracy: 0,
            hasResponse: false,
          ),
        ],
        attempts: <SpeakAttempt>[_attempt(qualityFlags: const <String>['no_speech_detected'])],
        prompts: prompts,
        localeTag: 'es-CL',
      );

      expect(result.qualityStatus, SpeakQualityStatus.noSpeechDetected);
      expect(result.speechRiskPercent, 100);
      expect(result.finalBand, SpeakFinalBand.marked);
      expect(result.qualityFlags, contains('no_speech_detected'));
    });

    test('keeps moderate-to-low penalties for partial but valid speech', () {
      final SpeakResultModel result = scoring.build(
        evaluations: const <SpeakEvaluation>[
          SpeakEvaluation(
            promptId: 'phrase_1',
            transcriptSimilarity: 0.74,
            responseMatched: true,
            fluencyPenalty: 0.25,
            intelligibilityPenalty: 0.2,
            flags: <String>[],
            wordsAccuracy: 0.78,
            hasResponse: true,
          ),
        ],
        attempts: <SpeakAttempt>[_attempt(onsetLatencyMs: 2300, pauseRatio: 0.18, speechRateWpm: 102)],
        prompts: prompts,
        localeTag: 'es-CL',
      );

      expect(result.qualityStatus, SpeakQualityStatus.ok);
      expect(result.accuracyPercent, greaterThan(70));
      expect(result.speechRiskPercent, lessThan(30));
      expect(result.wordsAccuracy, closeTo(0.78, 0.001));
    });



    test('correct phrase has high accuracy, low risk, and low band', () {
      final SpeakResultModel result = scoring.build(
        evaluations: const <SpeakEvaluation>[
          SpeakEvaluation(
            promptId: 'phrase_1',
            transcriptSimilarity: 0.96,
            responseMatched: true,
            fluencyPenalty: 0,
            intelligibilityPenalty: 0,
            flags: <String>[],
            wordsAccuracy: 0.95,
            hasResponse: true,
          ),
        ],
        attempts: <SpeakAttempt>[_attempt()],
        prompts: prompts,
        localeTag: 'es-CL',
      );

      expect(result.accuracyPercent, greaterThan(90));
      expect(result.speechRiskPercent, lessThan(10));
      expect(result.finalBand, SpeakFinalBand.low);
    });

    test('incorrect phrase has low accuracy and high risk', () {
      final SpeakResultModel result = scoring.build(
        evaluations: const <SpeakEvaluation>[
          SpeakEvaluation(
            promptId: 'phrase_1',
            transcriptSimilarity: 0.05,
            responseMatched: false,
            fluencyPenalty: 0.2,
            intelligibilityPenalty: 0.1,
            flags: <String>['low_phrase_accuracy'],
            wordsAccuracy: 0,
            hasResponse: true,
          ),
        ],
        attempts: <SpeakAttempt>[_attempt(speechRateWpm: 95)],
        prompts: prompts,
        localeTag: 'es-CL',
      );

      expect(result.accuracyPercent, lessThan(50));
      expect(result.speechRiskPercent, greaterThan(50));
      expect(<SpeakFinalBand>[SpeakFinalBand.moderate, SpeakFinalBand.marked], contains(result.finalBand));
    });

    test('does not invert high accuracy into high risk', () {
      final SpeakResultModel result = scoring.build(
        evaluations: const <SpeakEvaluation>[
          SpeakEvaluation(
            promptId: 'phrase_1',
            transcriptSimilarity: 0.9,
            responseMatched: true,
            fluencyPenalty: 0,
            intelligibilityPenalty: 0,
            flags: <String>[],
            wordsAccuracy: 0.9,
            hasResponse: true,
          ),
        ],
        attempts: <SpeakAttempt>[_attempt()],
        prompts: prompts,
        localeTag: 'es-CL',
      );

      expect(result.accuracyPercent, greaterThan(85));
      expect(result.speechRiskPercent, closeTo(100 - result.accuracyPercent, 0.001));
      expect(result.speechRiskPercent, lessThan(15));
    });

    test('noisy or clipped audio requests retry without clinical risk scoring', () {
      final SpeakResultModel result = scoring.build(
        evaluations: const <SpeakEvaluation>[
          SpeakEvaluation(
            promptId: 'phrase_1',
            transcriptSimilarity: 0.1,
            responseMatched: false,
            fluencyPenalty: 1,
            intelligibilityPenalty: 1,
            flags: <String>['low_phrase_accuracy'],
            wordsAccuracy: 0.1,
            hasResponse: true,
          ),
        ],
        attempts: <SpeakAttempt>[_attempt(qualityFlags: const <String>['speech_too_noisy'])],
        prompts: prompts,
        localeTag: 'es-CL',
      );

      expect(result.qualityStatus, SpeakQualityStatus.noisy);
      expect(result.summaryKey, 'speak_summary_quality_retry');
      expect(result.speechRiskPercent, 0);
      expect(result.finalBand, SpeakFinalBand.invalid);
    });

    test('does not allow fluency alone to push strong phrase/personal performance into marked band', () {
      final SpeakResultModel result = scoring.build(
        evaluations: const <SpeakEvaluation>[
          SpeakEvaluation(
            promptId: 'phrase_1',
            transcriptSimilarity: 1,
            responseMatched: true,
            fluencyPenalty: 0,
            intelligibilityPenalty: 0,
            flags: <String>[],
            wordsAccuracy: 1,
            hasResponse: true,
          ),
          SpeakEvaluation(
            promptId: 'question_first_name',
            transcriptSimilarity: 1,
            responseMatched: true,
            fluencyPenalty: 0,
            intelligibilityPenalty: 0,
            flags: <String>[],
            wordsAccuracy: 1,
            hasResponse: true,
          ),
        ],
        attempts: <SpeakAttempt>[
          _attempt(
            promptId: 'phrase_1',
            onsetLatencyMs: 5800,
            pauseRatio: 0.48,
            speechRateWpm: 58,
            meanPauseMs: 980,
            silenceRatio: 0.55,
          ),
          _attempt(
            promptId: 'question_first_name',
            onsetLatencyMs: 6400,
            pauseRatio: 0.52,
            speechRateWpm: 55,
            meanPauseMs: 1030,
            silenceRatio: 0.58,
          ),
        ],
        prompts: prompts,
        localeTag: 'es-CL',
      );

      expect(result.phraseScore, closeTo(1, 0.001));
      expect(result.personalScore, closeTo(1, 0.001));
      expect(result.fluencyScore, closeTo(0.6, 0.2));
      expect(result.accuracyPercent, greaterThan(85));
      expect(result.speechRiskPercent, lessThan(15));
      expect(result.finalBand, isNot(SpeakFinalBand.marked));
    });
  });

  test('SpeakVad computes pause metrics with >=200ms threshold', () {
    const SpeakVad vad = SpeakVad();
    final metrics = vad.fromPauses(pauseDurationsMs: const <int>[120, 200, 450, 1200], totalDurationMs: 4000);

    expect(metrics.pauseCount, 3);
    expect(metrics.longPauseCount, 1);
    expect(metrics.maxPauseMs, 1200);
    expect(metrics.pauseRatio, closeTo((200 + 450 + 1200) / 4000, 0.0001));
  });
}

SpeakAttempt _attempt({
  String promptId = 'phrase_1',
  int onsetLatencyMs = 1200,
  double pauseRatio = 0.1,
  double speechRateWpm = 95,
  double meanPauseMs = 300,
  double silenceRatio = 0.35,
  List<String> qualityFlags = const <String>[],
}) {
  final DateTime start = DateTime(2026, 1, 1, 10, 0, 0);
  final DateTime end = DateTime(2026, 1, 1, 10, 0, 4);
  return SpeakAttempt(
    promptId: promptId,
    audioPath: null,
    transcript: 'mi voz es clara hoy',
    startedAt: start,
    endedAt: end,
    latencyMs: onsetLatencyMs,
    durationMs: end.difference(start).inMilliseconds,
    wasRetried: false,
    onsetLatencyMs: onsetLatencyMs,
    pauseCount: 1,
    meanPauseMs: meanPauseMs,
    maxPauseMs: meanPauseMs.round(),
    pauseRatio: pauseRatio,
    speechRateWpm: speechRateWpm,
    speechRate: speechRateWpm / 60,
    articulationRateWpm: null,
    qualityStatus: qualityFlags.isEmpty ? 'quality_ok' : 'quality_invalid',
    qualityFlags: qualityFlags,
    rmsEnergy: 0.18,
    speechDurationMs: 2600,
    totalDurationMs: end.difference(start).inMilliseconds,
    silenceRatio: silenceRatio,
    noiseFloorDbfs: -60,
    recognitionConfidence: 0.86,
  );
}
