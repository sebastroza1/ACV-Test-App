import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';

import '../domain/alert_test_models.dart';

class AlertVoiceInstructionService {
  AlertVoiceInstructionService({FlutterTts? tts}) : _tts = tts ?? FlutterTts();

  final FlutterTts _tts;
  Timer? _timer;
  bool _isActive = false;
  int _index = 0;
  Future<void> Function()? onBeforeSpeak;
  Future<void> Function()? onAfterSpeak;

  bool get isActive => _isActive;

  Future<void> start(AlertKind kind) async {
    if (_isActive) return;
    _isActive = true;
    _index = 0;
    await _configureTts();
    await _speakNext(kind);
    _timer = Timer.periodic(const Duration(seconds: 10), (_) {
      unawaited(_speakNext(kind));
    });
  }

  Future<void> resumeIfNeeded(AlertKind kind) async {
    if (!_isActive) return;
    await _configureTts();
    await _speakNext(kind);
  }

  Future<void> stop() async {
    _isActive = false;
    _timer?.cancel();
    _timer = null;
    await _tts.stop();
  }

  Future<void> dispose() => stop();

  Future<void> _configureTts() async {
    try {
      await _tts.setLanguage('es-CL');
    } catch (_) {
      await _tts.setLanguage('es-ES');
    }
    await _tts.setSpeechRate(0.48);
    await _tts.setVolume(1);
    await _tts.setPitch(1);
    await _tts.awaitSpeakCompletion(true);
  }

  Future<void> _speakNext(AlertKind kind) async {
    if (!_isActive) return;
    final List<String> phrases = _phrasesFor(kind);
    final String phrase = phrases[_index % phrases.length];
    _index++;
    await onBeforeSpeak?.call();
    if (!_isActive) return;
    try {
      await _tts.speak(phrase);
    } finally {
      if (_isActive) {
        await onAfterSpeak?.call();
      }
    }
  }

  List<String> _phrasesFor(AlertKind kind) {
    if (kind == AlertKind.cardiovascular) {
      return const <String>[
        'Atención. Alerta cardiovascular detectada. Si hay dolor de pecho, falta de aire, desmayo o síntomas graves, llama al 131.',
        'El mensaje de emergencia se enviará al contacto registrado si no lo cancelas.',
        'Permanece con la persona y observa la hora de inicio de los síntomas.',
      ];
    }
    return const <String>[
      'Atención. Posible emergencia detectada. Mantén la calma.',
      'Si la persona tiene dificultad para hablar, caída facial o debilidad en un brazo, llama al 131.',
      'El mensaje de emergencia se enviará al contacto registrado si no lo cancelas.',
      'Permanece con la persona y observa la hora de inicio de los síntomas.',
    ];
  }
}
