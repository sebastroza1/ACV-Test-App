import 'dart:convert';

import 'package:flutter/services.dart';

/// Configuración dinámica leída desde JSON de assets.
class AppConfig {
  final double speechWeight;
  final double faceWeight;
  final double armWeight;
  final String targetPhrase;
  final int pauseThresholdMs;

  const AppConfig({
    required this.speechWeight,
    required this.faceWeight,
    required this.armWeight,
    required this.targetPhrase,
    required this.pauseThresholdMs,
  });

  static Future<AppConfig> load() async {
    final raw = await rootBundle.loadString('assets/config/app_config.json');
    final map = jsonDecode(raw) as Map<String, dynamic>;
    return AppConfig(
      speechWeight: (map['weights']['speech'] as num).toDouble(),
      faceWeight: (map['weights']['face'] as num).toDouble(),
      armWeight: (map['weights']['arm'] as num).toDouble(),
      targetPhrase: map['test_phrase'] as String,
      pauseThresholdMs: map['speech_pause_threshold_ms'] as int,
    );
  }
}
