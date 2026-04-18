class SpeakPauseMetrics {
  const SpeakPauseMetrics({
    required this.pauseCount,
    required this.meanPauseMs,
    required this.maxPauseMs,
    required this.pauseRatio,
    required this.longPauseCount,
    required this.totalPauseMs,
  });

  final int pauseCount;
  final double meanPauseMs;
  final int maxPauseMs;
  final double pauseRatio;
  final int longPauseCount;
  final int totalPauseMs;
}

class SpeakVad {
  const SpeakVad({this.pauseThresholdMs = 200, this.longPauseThresholdMs = 1000});

  final int pauseThresholdMs;
  final int longPauseThresholdMs;

  SpeakPauseMetrics fromPauses({required List<int> pauseDurationsMs, required int totalDurationMs}) {
    final List<int> filtered = pauseDurationsMs.where((int d) => d >= pauseThresholdMs).toList();
    if (filtered.isEmpty || totalDurationMs <= 0) {
      return const SpeakPauseMetrics(
        pauseCount: 0,
        meanPauseMs: 0,
        maxPauseMs: 0,
        pauseRatio: 0,
        longPauseCount: 0,
        totalPauseMs: 0,
      );
    }

    final int sum = filtered.fold<int>(0, (int prev, int e) => prev + e);
    final int maxPause = filtered.reduce((int a, int b) => a > b ? a : b);
    final int longPauseCount = filtered.where((int d) => d >= longPauseThresholdMs).length;

    return SpeakPauseMetrics(
      pauseCount: filtered.length,
      meanPauseMs: sum / filtered.length,
      maxPauseMs: maxPause,
      pauseRatio: (sum / totalDurationMs).clamp(0, 1).toDouble(),
      longPauseCount: longPauseCount,
      totalPauseMs: sum,
    );
  }
}
