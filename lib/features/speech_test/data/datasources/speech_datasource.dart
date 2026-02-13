import 'package:speech_to_text/speech_to_text.dart';

import '../../../../core/config/app_config.dart';

/// DataSource mock: deja preparada integración real con speech_to_text.
abstract class SpeechDataSource {
  Future<Map<String, dynamic>> run();
}

class SpeechDataSourceMock implements SpeechDataSource {
  final AppConfig config;
  final SpeechToText _speech = SpeechToText();

  SpeechDataSourceMock(this.config);

  @override
  Future<Map<String, dynamic>> run() async {
    await _speech.initialize();
    // En emulador devolvemos valores estables simulados para flujo FAST.
    return {
      'wpm': 92.0,
      'pauses': 2,
      'errorRate': 0.18,
      'score': 68.0,
      'targetPhrase': config.targetPhrase,
    };
  }
}
