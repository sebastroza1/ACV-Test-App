import 'package:acv_test_app/features/speech_test/domain/entities/speak_attempt.dart';
import 'package:acv_test_app/features/speech_test/domain/entities/speak_evaluation.dart';
import 'package:acv_test_app/features/speech_test/domain/entities/speak_prompt.dart';
import 'package:acv_test_app/features/speech_test/domain/entities/speak_result_model.dart';
import 'package:acv_test_app/features/speech_test/domain/entities/speech_assessment.dart';
import 'package:acv_test_app/features/speech_test/domain/services/speech_scoring.dart';
import 'package:acv_test_app/features/speech_test/domain/services/speak_audio_quality_service.dart';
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

    test('marks failed quality when response is empty/too short', () {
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
        attempts: <SpeakAttempt>[_attempt(qualityFlags: const <String>['speech_empty', 'speech_too_short'])],
        prompts: prompts,
        localeTag: 'es-CL',
      );

      expect(result.qualityStatus, SpeakQualityStatus.failed);
      expect(result.summaryKey, 'speak_summary_quality_retry');
      expect(result.qualityFlags, contains('speech_empty'));
      expect(result.finalBand, SpeakFinalBand.low);
    });

    test('marks omitted speech with no attempts as inconclusive quality failure', () {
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
        attempts: const <SpeakAttempt>[],
        prompts: prompts,
        localeTag: 'es-CL',
      );

      expect(result.qualityStatus, SpeakQualityStatus.failed);
      expect(result.qualityFlags, contains('speech_empty'));
      expect(result.summaryKey, 'speak_summary_quality_retry');
    });

    test('treats severe clipped audio status as inconclusive quality failure', () {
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
        ],
        attempts: <SpeakAttempt>[_attempt(qualityFlags: const <String>['speech_clipping_detected'], qualityStatus: 'quality_failed')],
        prompts: prompts,
        localeTag: 'es-CL',
      );

      expect(result.qualityStatus, SpeakQualityStatus.failed);
      expect(result.summaryKey, 'speak_summary_quality_retry');
      expect(result.finalBand, SpeakFinalBand.low);
    });


    test('allows degraded clipped audio to remain scoreable when transcript is valid', () {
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
        ],
        attempts: <SpeakAttempt>[_attempt(qualityFlags: const <String>['speech_clipping_detected'], qualityStatus: 'quality_degraded')],
        prompts: prompts,
        localeTag: 'es-CL',
      );

      expect(result.qualityStatus, SpeakQualityStatus.degraded);
      expect(result.summaryKey, isNot('speak_summary_quality_retry'));
      expect(result.finalBand, isNot(SpeakFinalBand.marked));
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
      expect(result.finalScore, greaterThan(40));
      expect(result.wordsAccuracy, closeTo(0.78, 0.001));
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
      expect(result.finalScore, greaterThan(75));
      expect(result.finalBand, isNot(SpeakFinalBand.marked));
    });

    test('applies onset latency thresholds for moderate and high delay', () {
      SpeakResultModel resultFor(int onsetLatencyMs) => scoring.build(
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
            ],
            attempts: <SpeakAttempt>[_attempt(onsetLatencyMs: onsetLatencyMs, speechRateWpm: 95)],
            prompts: prompts,
            localeTag: 'es-CL',
          );

      expect(resultFor(1800).speechFlags, isNot(contains('delayed_response_moderate')));
      expect(resultFor(3000).speechFlags, contains('delayed_response_moderate'));
      expect(resultFor(6000).speechFlags, contains('delayed_response_high'));
    });

    test('uses quality score separately from FAST risk and flags fluency observations', () {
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
            onsetLatencyMs: 5150,
            pauseRatio: 0.52,
            speechRateWpm: 40,
            meanPauseMs: 1500,
          ),
          _attempt(
            promptId: 'question_first_name',
            onsetLatencyMs: 5150,
            pauseRatio: 0.52,
            speechRateWpm: 40,
            meanPauseMs: 1500,
          ),
        ],
        prompts: prompts,
        localeTag: 'es-CL',
      );

      expect(result.phraseScore * 100, closeTo(90, 0.1));
      expect(result.personalScore * 100, closeTo(100, 0.1));
      expect(result.fluencyScore * 100, closeTo(50, 0.1));
      expect(result.finalScore, closeTo(76, 0.1));
      expect(100 - result.finalScore, closeTo(24, 0.1));
      expect(result.finalBand, SpeakFinalBand.mild);
      expect(result.speechFlags, contains('fluency_observation'));
    });

    test('keeps paused but clear speech in observation range without alert', () {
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
          _attempt(promptId: 'phrase_1', onsetLatencyMs: 2500, pauseRatio: 0.28, speechRateWpm: 62, articulationRateWpm: 105, meanPauseMs: 450, maxPauseMs: 900),
          _attempt(promptId: 'question_first_name', onsetLatencyMs: 2500, pauseRatio: 0.25, speechRateWpm: 58, articulationRateWpm: 110, meanPauseMs: 430, maxPauseMs: 850),
        ],
        prompts: prompts,
        localeTag: 'es-CL',
      );

      expect(result.qualityStatus, SpeakQualityStatus.ok);
      expect(result.fluencyScore, greaterThanOrEqualTo(0.6));
      expect(result.finalBand, isNot(SpeakFinalBand.marked));
      expect(result.speechFlags, isNot(contains('long_pause_detected')));
      expect(result.speechFlags, isNot(contains('fluency_alert')));
    });

    test('natural pauses under 1000ms do not trigger long pause or fluency alert', () {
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
        ],
        attempts: <SpeakAttempt>[_attempt(onsetLatencyMs: 1800, pauseRatio: 0.18, speechRateWpm: 72, articulationRateWpm: 105, meanPauseMs: 450, maxPauseMs: 600)],
        prompts: prompts,
        localeTag: 'es-CL',
      );

      expect(result.fluencyScore * 100, greaterThan(60));
      expect(result.speechFlags, isNot(contains('long_pause_detected')));
      expect(result.speechFlags, isNot(contains('fluency_alert')));
    });


    test('keeps fast clear speech with moderate onset scoreable and non-alert', () {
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
          _attempt(promptId: 'phrase_1', onsetLatencyMs: 2164, pauseRatio: 0.08, speechRateWpm: 180, articulationRateWpm: 170, meanPauseMs: 0, maxPauseMs: 0),
          _attempt(promptId: 'question_first_name', onsetLatencyMs: 2164, pauseRatio: 0.08, speechRateWpm: 170, articulationRateWpm: 165, meanPauseMs: 0, maxPauseMs: 0),
        ],
        prompts: prompts,
        localeTag: 'es-CL',
      );

      expect(result.qualityStatus, isNot(SpeakQualityStatus.failed));
      expect(result.fluencyScore, greaterThanOrEqualTo(0.6));
      expect(result.finalBand, isNot(SpeakFinalBand.marked));
      expect(result.speechFlags, isNot(contains('fluency_alert')));
    });


    test('uses conservative quality metrics through scoring for leading and trailing silence', () {
      const SpeakAudioQualityService qualityService = SpeakAudioQualityService();
      final quality = qualityService.analyzeLevels(
        rawLevels: <double>[
          ...List<double>.filled(25, 0.01),
          ...List<double>.filled(60, 0.25),
          ...List<double>.filled(50, 0.01),
        ],
        totalDurationMs: 2700,
        wordCount: 4,
        hasTranscript: true,
      );
      final DateTime start = DateTime(2026, 1, 1, 10, 0, 0);
      final DateTime end = start.add(const Duration(milliseconds: 2700));
      final SpeakAttempt attempt = SpeakAttempt(
        promptId: 'phrase_1',
        audioPath: null,
        transcript: 'mi voz clara hoy',
        startedAt: start,
        endedAt: end,
        latencyMs: quality.metrics.onsetLatencyMs,
        durationMs: quality.metrics.totalDurationMs,
        wasRetried: false,
        onsetLatencyMs: quality.metrics.onsetLatencyMs,
        pauseCount: quality.metrics.pauseCount,
        meanPauseMs: quality.metrics.meanPauseMs,
        maxPauseMs: quality.metrics.maxPauseMs,
        pauseRatio: quality.metrics.pauseRatio,
        speechRateWpm: quality.metrics.speechRateWpm,
        speechRate: quality.metrics.speechRateWpm / 60,
        articulationRateWpm: quality.metrics.articulationRateWpm,
        qualityStatus: 'quality_${quality.status.name}',
        qualityFlags: quality.flags,
        rmsEnergy: quality.metrics.averageLevel,
        speechDurationMs: quality.metrics.voicedDurationMs,
        totalDurationMs: quality.metrics.totalDurationMs,
        silenceRatio: 1.0 - (quality.metrics.voicedDurationMs / quality.metrics.totalDurationMs).clamp(0, 1).toDouble(),
        firstSpeechFrame: quality.metrics.firstSpeechFrame,
        lastSpeechFrame: quality.metrics.lastSpeechFrame,
        speechWindowDurationMs: quality.metrics.speechWindowDurationMs,
        recognitionConfidence: 0.9,
      );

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
        attempts: <SpeakAttempt>[attempt],
        prompts: prompts,
        localeTag: 'es-CL',
      );

      final SpeechAssessment assessment = SpeechAssessment(
        wordsPerMinute: attempt.speechRateWpm,
        pauseCount: attempt.pauseCount,
        errorRate: 0,
        score: result.finalScore,
        transcript: attempt.transcript,
        speakRiskLabel: 'speak_risk_mild',
        speakSummaryKey: result.summaryKey,
        flags: result.speechFlags,
        phraseRepetitionScore: result.phraseScore * 100,
        personalResponseScore: result.personalScore * 100,
        fluencyScore: result.fluencyScore * 100,
        onsetLatencyMs: result.onsetLatencyMs,
        meanPauseMs: result.meanPauseMs,
        maxPauseMs: result.maxPauseMs,
        pauseRatio: result.pauseRatio,
        qualityStatus: result.qualityStatus.name,
        qualityFlags: result.qualityFlags,
        articulationRateWpm: attempt.articulationRateWpm,
        firstSpeechFrame: attempt.firstSpeechFrame,
        lastSpeechFrame: attempt.lastSpeechFrame,
        speechWindowDurationMs: attempt.speechWindowDurationMs,
        voicedDurationMs: attempt.speechDurationMs,
        totalDurationMs: attempt.totalDurationMs,
      );

      expect(quality.status.name, isNot('failed'));
      expect(assessment.hasValidAudio, isTrue);
      expect(attempt.speechRateWpm, lessThanOrEqualTo(250));
      expect(attempt.pauseCount, 0);
      expect(attempt.pauseRatio, 0);
      expect(result.fluencyScore, greaterThanOrEqualTo(0.6));
      expect(() => assessment.fastRiskScore, returnsNormally);
    });

    test('real long pause triggers long_pause_detected', () {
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
        ],
        attempts: <SpeakAttempt>[_attempt(onsetLatencyMs: 1800, pauseRatio: 0.3, speechRateWpm: 70, articulationRateWpm: 110, meanPauseMs: 650, maxPauseMs: 1200)],
        prompts: prompts,
        localeTag: 'es-CL',
      );

      expect(result.speechFlags, contains('long_pause_detected'));
    });

    test('invalid audio assessment does not produce FAST risk', () {
      const SpeechAssessment assessment = SpeechAssessment(
        wordsPerMinute: 0,
        pauseCount: 0,
        errorRate: 1,
        score: 30,
        transcript: '',
        qualityFlags: <String>['speech_empty'],
      );

      expect(assessment.hasValidAudio, isFalse);
      expect(() => assessment.fastRiskScore, throwsStateError);
    });

    test('quality/risk inversion examples remain explicit', () {
      expect(100 - 86, 14);
      expect(14, lessThan(50));
      expect(100 - 30, 70);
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
  int? maxPauseMs,
  double? articulationRateWpm,
  String transcript = 'mi voz es clara hoy',
  double silenceRatio = 0.35,
  List<String> qualityFlags = const <String>[],
  String qualityStatus = 'quality_ok',
}) {
  final DateTime start = DateTime(2026, 1, 1, 10, 0, 0);
  final DateTime end = DateTime(2026, 1, 1, 10, 0, 4);
  return SpeakAttempt(
    promptId: promptId,
    audioPath: null,
    transcript: transcript,
    startedAt: start,
    endedAt: end,
    latencyMs: onsetLatencyMs,
    durationMs: end.difference(start).inMilliseconds,
    wasRetried: false,
    onsetLatencyMs: onsetLatencyMs,
    pauseCount: 1,
    meanPauseMs: meanPauseMs,
    maxPauseMs: maxPauseMs ?? meanPauseMs.round(),
    pauseRatio: pauseRatio,
    speechRateWpm: speechRateWpm,
    speechRate: speechRateWpm / 60,
    articulationRateWpm: articulationRateWpm,
    qualityStatus: qualityStatus,
    qualityFlags: qualityFlags,
    rmsEnergy: 0.18,
    speechDurationMs: 2600,
    totalDurationMs: end.difference(start).inMilliseconds,
    silenceRatio: silenceRatio,
    firstSpeechFrame: 25,
    lastSpeechFrame: 154,
    speechWindowDurationMs: 2600,
    recognitionConfidence: 0.86,
  );
}
