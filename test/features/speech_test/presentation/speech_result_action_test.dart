import 'package:acv_test_app/features/speech_test/domain/entities/speech_assessment.dart';
import 'package:acv_test_app/features/speech_test/presentation/pages/speech_test_page.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('empty/omitted Speech assessment is inconclusive', () {
    final SpeechAssessment assessment = inconclusiveSpeechAssessment();

    expect(assessment.speakRiskLabel, 'speak_risk_inconclusive');
    expect(assessment.speakSummaryKey, 'speak_summary_quality_retry');
    expect(assessment.qualityFlags, contains('speech_empty'));
    expect(assessment.hasValidAudio, isFalse);
    expect(() => assessment.fastRiskScore, throwsStateError);
  });

  test('uses retry as primary action for inconclusive Speech result', () {
    const SpeechAssessment assessment = SpeechAssessment(
      wordsPerMinute: 0,
      pauseCount: 0,
      errorRate: 1,
      score: 30,
      transcript: '',
      speakRiskLabel: 'speak_risk_inconclusive',
      qualityFlags: <String>['speech_empty'],
    );

    expect(speechResultPrimaryActionKey(assessment), 'speak_result_retry_button');
  });

  test('uses continue as primary action for degraded but valid Speech result', () {
    const SpeechAssessment assessment = SpeechAssessment(
      wordsPerMinute: 90,
      pauseCount: 1,
      errorRate: 0,
      score: 86,
      transcript: 'respuesta clara',
      qualityStatus: 'degraded',
      qualityFlags: <String>['speech_low_volume'],
    );

    expect(assessment.hasValidAudio, isTrue);
    expect(speechResultPrimaryActionKey(assessment), 'module_continue');
    expect(assessment.fastRiskScore, 14);
  });

  test('does not record visual FAST state for inconclusive Speech result', () {
    const SpeechAssessment assessment = SpeechAssessment(
      wordsPerMinute: 0,
      pauseCount: 0,
      errorRate: 1,
      score: 30,
      transcript: '',
      speakRiskLabel: 'speak_risk_inconclusive',
      qualityFlags: <String>['speech_empty'],
    );

    expect(shouldRecordSpeechVisualState(assessment, recordVisualState: true), isFalse);
  });
}
