import 'dart:math';

import '../entities/speak_audio_metrics.dart';
import '../entities/speak_audio_quality.dart';
import '../entities/speak_result_model.dart';

class SpeakAudioQualityService {
  const SpeakAudioQualityService({
    this.frameMs = 20,
    this.noiseCalibrationMs = 500,
    this.speechMarginDb = 6,
    this.minSpeechRunMs = 60,
    this.mergeGapMs = 150,
    this.pauseThresholdMs = 200,
    this.longPauseThresholdMs = 1000,
  });

  final int frameMs;
  final int noiseCalibrationMs;
  final double speechMarginDb;
  final int minSpeechRunMs;
  final int mergeGapMs;
  final int pauseThresholdMs;
  final int longPauseThresholdMs;

  SpeakAudioQuality analyzeLevels({
    required List<double> rawLevels,
    required int totalDurationMs,
    required int wordCount,
    required bool hasTranscript,
  }) {
    final List<double> levels = rawLevels.map((double e) => e.clamp(0, 1).toDouble()).toList();
    final int inferredTotalMs = totalDurationMs > 0 ? totalDurationMs : levels.length * frameMs;
    final List<double> dbfs = levels.map(_levelToDbfs).toList();
    final double noiseFloorDbfs = _estimateNoiseFloor(dbfs);
    final List<bool> speechFrames = _speechFrames(dbfs, noiseFloorDbfs);
    final List<bool> mergedFrames = _mergeShortGaps(speechFrames);

    final int firstSpeechFrame = mergedFrames.indexWhere((bool e) => e);
    final int lastSpeechFrame = mergedFrames.lastIndexWhere((bool e) => e);
    final int voicedFrames = mergedFrames.where((bool e) => e).length;
    final int voicedDurationMs = voicedFrames * frameMs;
    final int speechWindowDurationMs = firstSpeechFrame < 0 || lastSpeechFrame < 0 ? 0 : (lastSpeechFrame - firstSpeechFrame + 1) * frameMs;
    final int onsetLatencyMs = firstSpeechFrame < 0 ? inferredTotalMs : firstSpeechFrame * frameMs;
    final List<int> pauseDurationsMs = firstSpeechFrame < 0 ? const <int>[] : _pauseDurations(mergedFrames.sublist(firstSpeechFrame, lastSpeechFrame + 1));
    final List<int> validPauses = pauseDurationsMs.where((int e) => e >= pauseThresholdMs).toList();
    final int totalPauseMs = validPauses.fold<int>(0, (int previous, int value) => previous + value);
    final double averageLevel = levels.isEmpty ? 0 : levels.reduce((double a, double b) => a + b) / levels.length;
    final double averageLevelDbfs = _levelToDbfs(averageLevel);
    final double clippingRatio = _clippingRatio(levels);
    final double speechRateWpm = _ratePerMinute(wordCount: wordCount, durationMs: speechWindowDurationMs, maxWpm: 250);
    final double articulationRateWpm = _ratePerMinute(wordCount: wordCount, durationMs: voicedDurationMs, maxWpm: 300);

    final SpeakAudioMetrics metrics = SpeakAudioMetrics(
      frameMs: frameMs,
      totalDurationMs: inferredTotalMs,
      voicedDurationMs: voicedDurationMs,
      firstSpeechFrame: firstSpeechFrame,
      lastSpeechFrame: lastSpeechFrame,
      speechWindowDurationMs: speechWindowDurationMs,
      onsetLatencyMs: onsetLatencyMs,
      pauseCount: validPauses.length,
      longPauseCount: validPauses.where((int e) => e > longPauseThresholdMs).length,
      meanPauseMs: validPauses.isEmpty ? 0 : totalPauseMs / validPauses.length,
      maxPauseMs: validPauses.isEmpty ? 0 : validPauses.reduce(max),
      pauseRatio: speechWindowDurationMs <= 0 ? 0 : (totalPauseMs / speechWindowDurationMs).clamp(0, 1).toDouble(),
      averageLevel: averageLevel,
      averageLevelDbfs: averageLevelDbfs,
      noiseFloorDbfs: noiseFloorDbfs,
      clippingRatio: clippingRatio,
      speechRateWpm: speechRateWpm,
      articulationRateWpm: articulationRateWpm,
    );

    final List<String> flags = _flags(metrics: metrics, hasTranscript: hasTranscript);
    final SpeakQualityStatus status = _statusFor(flags: flags, metrics: metrics);
    return SpeakAudioQuality(status: status, flags: flags..sort(), metrics: metrics);
  }

  List<String> _flags({required SpeakAudioMetrics metrics, required bool hasTranscript}) {
    final List<String> flags = <String>[];
    final double separationDb = metrics.averageLevelDbfs - metrics.noiseFloorDbfs;
    if (!hasTranscript || metrics.voicedDurationMs <= 0) flags.add('speech_empty');
    if (metrics.voicedDurationMs < 800 && metrics.totalDurationMs > 0) flags.add('speech_too_short');
    if (metrics.noiseFloorDbfs > -28 && separationDb < 10) flags.add('speech_too_noisy');
    if (metrics.averageLevelDbfs < -42 || separationDb < 5) flags.add('speech_low_volume');
    if (metrics.clippingRatio > 0.01) flags.add('speech_clipping_detected');
    if (metrics.totalDurationMs <= 0) flags.add('speech_unstable_capture');
    return flags;
  }

  SpeakQualityStatus _statusFor({required List<String> flags, required SpeakAudioMetrics metrics}) {
    if (flags.isEmpty) return SpeakQualityStatus.ok;
    final double separationDb = metrics.averageLevelDbfs - metrics.noiseFloorDbfs;
    if (flags.contains('speech_empty') || flags.contains('speech_unstable_capture')) return SpeakQualityStatus.failed;
    if (flags.contains('speech_too_short') && metrics.voicedDurationMs < 400) return SpeakQualityStatus.failed;
    if (flags.contains('speech_clipping_detected') && metrics.clippingRatio > 0.05) return SpeakQualityStatus.failed;
    if (flags.contains('speech_too_noisy') && metrics.noiseFloorDbfs > -22 && separationDb < 3) return SpeakQualityStatus.failed;
    return SpeakQualityStatus.degraded;
  }

  double _estimateNoiseFloor(List<double> dbfs) {
    if (dbfs.isEmpty) return -80;
    final int calibrationFrames = max(1, noiseCalibrationMs ~/ frameMs).clamp(1, dbfs.length).toInt();
    final List<double> calibration = dbfs.take(calibrationFrames).toList()..sort();
    final int calibrationIndex = (calibration.length * 0.3).floor().clamp(0, calibration.length - 1).toInt();
    double floor = calibration[calibrationIndex];
    for (final double frame in dbfs.skip(calibrationFrames)) {
      if (frame < floor + 3) {
        floor = (floor * 0.95) + (frame * 0.05);
      }
    }
    return floor.clamp(-80, 0).toDouble();
  }

  List<bool> _speechFrames(List<double> dbfs, double noiseFloorDbfs) {
    final List<bool> frames = <bool>[];
    int run = 0;
    final int minRunFrames = max(1, minSpeechRunMs ~/ frameMs);
    for (final double frame in dbfs) {
      final bool active = frame >= noiseFloorDbfs + speechMarginDb;
      run = active ? run + 1 : 0;
      frames.add(run >= minRunFrames);
    }
    return frames;
  }

  List<bool> _mergeShortGaps(List<bool> speechFrames) {
    final List<bool> merged = <bool>[...speechFrames];
    final int mergeFrames = max(1, mergeGapMs ~/ frameMs);
    int index = 0;
    while (index < merged.length) {
      if (merged[index]) {
        index++;
        continue;
      }
      final int start = index;
      while (index < merged.length && !merged[index]) {
        index++;
      }
      final int end = index;
      final bool surroundedBySpeech = start > 0 && end < merged.length && merged[start - 1] && merged[end];
      if (surroundedBySpeech && end - start <= mergeFrames) {
        for (int i = start; i < end; i++) {
          merged[i] = true;
        }
      }
    }
    return merged;
  }

  List<int> _pauseDurations(List<bool> speechFrames) {
    final List<int> pauses = <int>[];
    bool seenSpeech = false;
    int silenceFrames = 0;
    for (final bool frame in speechFrames) {
      if (frame) {
        if (seenSpeech && silenceFrames > 0) {
          pauses.add(silenceFrames * frameMs);
        }
        seenSpeech = true;
        silenceFrames = 0;
      } else if (seenSpeech) {
        silenceFrames++;
      }
    }
    return pauses;
  }

  double _ratePerMinute({required int wordCount, required int durationMs, required double maxWpm}) {
    if (durationMs < 500 || wordCount <= 0) return 0;
    return (wordCount / (durationMs / 60000)).clamp(0, maxWpm).toDouble();
  }

  double _clippingRatio(List<double> levels) {
    if (levels.isEmpty) return 0;
    int clippedFrames = 0;
    int run = 0;
    for (final double level in levels) {
      if (level >= 0.99) {
        run++;
      } else {
        if (run >= 2) clippedFrames += run;
        run = 0;
      }
    }
    if (run >= 2) clippedFrames += run;
    return clippedFrames / levels.length;
  }

  double _levelToDbfs(double level) {
    final double safe = max(level, 0.0001);
    return (20 * log(safe) / ln10).clamp(-80, 0).toDouble();
  }
}
