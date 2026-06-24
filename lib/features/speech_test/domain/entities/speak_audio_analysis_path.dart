enum SpeechAudioAnalysisPath {
  raw,
  analysisConservative,
  operationalStt,
}

abstract interface class SpeechEnhancementAdapter {
  SpeechAudioAnalysisPath get outputPath;

  Future<List<double>> prepareForStt(List<double> normalizedPcmOrLevels);
}
