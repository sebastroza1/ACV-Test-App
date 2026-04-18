import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

class AudioFeatures {
  const AudioFeatures({
    required this.rmsEnergy,
    required this.speechDurationMs,
    required this.totalDurationMs,
    required this.silenceRatio,
    required this.speechRate,
    required this.frameRms,
  });

  final double rmsEnergy;
  final int speechDurationMs;
  final int totalDurationMs;
  final double silenceRatio;
  final double speechRate;
  final List<double> frameRms;
}

class AudioFeatureExtractor {
  const AudioFeatureExtractor({this.frameMs = 20, this.speechThreshold = 0.08});

  final int frameMs;
  final double speechThreshold;

  Future<AudioFeatures> extract({
    required String? audioPath,
    required int fallbackTotalDurationMs,
    required int wordCount,
    required List<double> fallbackLevels,
  }) async {
    if (audioPath != null && audioPath.isNotEmpty) {
      final File wavFile = File(audioPath);
      if (await wavFile.exists()) {
        final AudioFeatures? parsed = await _fromWav(wavFile, wordCount);
        if (parsed != null) {
          return parsed;
        }
      }
    }

    return _fromLevels(
      levels: fallbackLevels,
      totalDurationMs: fallbackTotalDurationMs,
      wordCount: wordCount,
    );
  }

  Future<AudioFeatures?> _fromWav(File file, int wordCount) async {
    final Uint8List bytes = await file.readAsBytes();
    if (bytes.length < 44) {
      return null;
    }
    final ByteData data = ByteData.sublistView(bytes);
    final int sampleRate = data.getUint32(24, Endian.little);
    final int bitsPerSample = data.getUint16(34, Endian.little);
    final int channels = data.getUint16(22, Endian.little);
    if (bitsPerSample != 16 || channels <= 0 || sampleRate <= 0) {
      return null;
    }

    final int dataStart = 44;
    final int bytesPerSample = bitsPerSample ~/ 8;
    final int frameSamples = max(1, (sampleRate * frameMs) ~/ 1000);
    final int stepBytes = bytesPerSample * channels;
    final int sampleCount = (bytes.length - dataStart) ~/ stepBytes;
    if (sampleCount <= 0) {
      return null;
    }

    final List<double> frameRms = <double>[];
    int speechFrames = 0;

    for (int i = 0; i < sampleCount; i += frameSamples) {
      final int end = min(sampleCount, i + frameSamples);
      double sumSquares = 0;
      int n = 0;
      for (int s = i; s < end; s++) {
        final int offset = dataStart + (s * stepBytes);
        final int sample = data.getInt16(offset, Endian.little);
        final double normalized = sample / 32768.0;
        sumSquares += normalized * normalized;
        n++;
      }
      final double rms = n == 0 ? 0 : sqrt(sumSquares / n).clamp(0, 1).toDouble();
      frameRms.add(rms);
      if (rms >= speechThreshold) {
        speechFrames++;
      }
    }

    final int totalDurationMs = (sampleCount / sampleRate * 1000).round();
    final int speechDurationMs = speechFrames * frameMs;
    final double silenceRatio = totalDurationMs <= 0 ? 1 : (1 - (speechDurationMs / totalDurationMs)).clamp(0, 1).toDouble();
    final double rmsEnergy = frameRms.isEmpty ? 0 : frameRms.reduce((double a, double b) => a + b) / frameRms.length;
    final double speechRate = speechDurationMs <= 0 ? 0 : wordCount / (speechDurationMs / 60000);

    return AudioFeatures(
      rmsEnergy: rmsEnergy,
      speechDurationMs: speechDurationMs,
      totalDurationMs: totalDurationMs,
      silenceRatio: silenceRatio,
      speechRate: speechRate,
      frameRms: frameRms,
    );
  }

  AudioFeatures _fromLevels({required List<double> levels, required int totalDurationMs, required int wordCount}) {
    if (levels.isEmpty) {
      return AudioFeatures(
        rmsEnergy: 0,
        speechDurationMs: 0,
        totalDurationMs: totalDurationMs,
        silenceRatio: 1,
        speechRate: 0,
        frameRms: const <double>[],
      );
    }

    final List<double> frameRms = levels.map((double e) => e.clamp(0, 1).toDouble()).toList();
    final int speechFrames = frameRms.where((double e) => e >= speechThreshold).length;
    final int inferredTotalMs = totalDurationMs > 0 ? totalDurationMs : frameRms.length * frameMs;
    final int speechDurationMs = speechFrames * frameMs;
    final double silenceRatio = inferredTotalMs <= 0 ? 1 : (1 - (speechDurationMs / inferredTotalMs)).clamp(0, 1).toDouble();
    final double rmsEnergy = frameRms.reduce((double a, double b) => a + b) / frameRms.length;
    final double speechRate = speechDurationMs <= 0 ? 0 : wordCount / (speechDurationMs / 60000);

    return AudioFeatures(
      rmsEnergy: rmsEnergy,
      speechDurationMs: speechDurationMs,
      totalDurationMs: inferredTotalMs,
      silenceRatio: silenceRatio,
      speechRate: speechRate,
      frameRms: frameRms,
    );
  }
}
