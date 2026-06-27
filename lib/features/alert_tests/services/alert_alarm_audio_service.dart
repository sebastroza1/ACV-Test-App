import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// Reproduce la alarma de emergencia con una configuración "best effort".
///
/// En Android se intenta usar una alarma nativa con STREAM_ALARM/USAGE_ALARM y
/// volumen temporal máximo del canal de alarma. Android no garantiza salida
/// simultánea por bocina y audífonos/Bluetooth en todos los dispositivos.
class AlertAlarmAudioService {
  AlertAlarmAudioService({AudioPlayer? player}) : _player = player ?? AudioPlayer(playerId: 'alert_alarm_player');

  static const MethodChannel _channel = MethodChannel('acv_test_app/alert_audio');
  static final Uint8List _alarmTone = _buildAlarmToneWavBytes();

  final AudioPlayer _player;
  Timer? _volumeRampTimer;
  bool _isActive = false;
  bool _usingNativeAlarm = false;
  double _targetVolume = 1;

  bool get isActive => _isActive;

  Future<void> start() async {
    if (_isActive) return;
    _isActive = true;
    _targetVolume = 1;
    _usingNativeAlarm = await _startNativeAlarm(volume: 0.12);
    if (!_usingNativeAlarm) {
      await _startFallbackAlarm(volume: 0.12);
    }
    _startVolumeRamp();
  }

  Future<void> softenForVoice() async {
    if (!_isActive) return;
    _targetVolume = 0.35;
    await _setAlarmVolume(0.35);
  }

  Future<void> restoreAfterVoice() async {
    if (!_isActive) return;
    _targetVolume = 1;
    await _setAlarmVolume(1);
  }

  Future<void> resumeIfNeeded() async {
    if (!_isActive) return;
    if (_usingNativeAlarm) {
      final bool resumed = await _startNativeAlarm(volume: _targetVolume);
      _usingNativeAlarm = resumed;
      if (resumed) return;
      await _startFallbackAlarm(volume: _targetVolume);
      return;
    }
    await _player.resume();
    await _player.setVolume(_targetVolume);
  }

  Future<void> stop() async {
    if (!_isActive) return;
    _isActive = false;
    _volumeRampTimer?.cancel();
    _volumeRampTimer = null;
    await _stopNativeAlarm();
    await _player.stop();
    _usingNativeAlarm = false;
  }

  Future<void> dispose() async {
    _isActive = false;
    _volumeRampTimer?.cancel();
    await _stopNativeAlarm();
    await _player.dispose();
    _usingNativeAlarm = false;
  }

  void _startVolumeRamp() {
    _volumeRampTimer?.cancel();
    const Duration rampDuration = Duration(seconds: 5);
    const Duration step = Duration(milliseconds: 250);
    const double startVolume = 0.12;
    final int totalTicks = rampDuration.inMilliseconds ~/ step.inMilliseconds;
    _volumeRampTimer = Timer.periodic(step, (Timer timer) {
      if (!_isActive) {
        timer.cancel();
        return;
      }
      final double progress = (timer.tick / totalTicks).clamp(0, 1).toDouble();
      final double nextVolume = startVolume + ((1 - startVolume) * progress);
      _targetVolume = nextVolume;
      unawaited(_setAlarmVolume(nextVolume));
      if (progress >= 1) {
        _targetVolume = 1;
        unawaited(_setAlarmVolume(1));
        timer.cancel();
      }
    });
  }

  Future<void> _startFallbackAlarm({required double volume}) async {
    await _player.setReleaseMode(ReleaseMode.loop);
    await _player.play(BytesSource(_alarmTone), volume: volume);
  }

  Future<void> _setAlarmVolume(double volume) async {
    if (_usingNativeAlarm) {
      try {
        await _channel.invokeMethod<void>('setNativeAlarmVolume', <String, double>{'volume': volume});
        return;
      } on PlatformException {
        // Best effort: fall back to the Flutter player volume below.
      } on MissingPluginException {
        // Non-Android or native channel unavailable.
      }
    }
    await _player.setVolume(volume);
  }

  Future<bool> _startNativeAlarm({required double volume}) async {
    if (!Platform.isAndroid) return false;
    try {
      await _channel.invokeMethod<void>('startNativeAlarm', <String, double>{'volume': volume});
      return true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> _stopNativeAlarm() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('stopNativeAlarm');
    } on PlatformException {
      // Best effort.
    } on MissingPluginException {
      // Best effort.
    }
  }
}

Uint8List _buildAlarmToneWavBytes() {
  const int sampleRate = 44100;
  const int durationMs = 700;
  final int totalSamples = (sampleRate * (durationMs / 1000)).round();
  final ByteData wav = ByteData(44 + totalSamples * 2);

  void putString(int offset, String value) {
    for (int index = 0; index < value.length; index++) {
      wav.setUint8(offset + index, value.codeUnitAt(index));
    }
  }

  putString(0, 'RIFF');
  wav.setUint32(4, 36 + totalSamples * 2, Endian.little);
  putString(8, 'WAVE');
  putString(12, 'fmt ');
  wav.setUint32(16, 16, Endian.little);
  wav.setUint16(20, 1, Endian.little);
  wav.setUint16(22, 1, Endian.little);
  wav.setUint32(24, sampleRate, Endian.little);
  wav.setUint32(28, sampleRate * 2, Endian.little);
  wav.setUint16(32, 2, Endian.little);
  wav.setUint16(34, 16, Endian.little);
  putString(36, 'data');
  wav.setUint32(40, totalSamples * 2, Endian.little);

  for (int i = 0; i < totalSamples; i++) {
    final double t = i / sampleRate;
    final double frequency = i < totalSamples ~/ 2 ? 660 : 880;
    final double attack = (i / (sampleRate * 0.06)).clamp(0, 1).toDouble();
    final double release = ((totalSamples - i) / (sampleRate * 0.08)).clamp(0, 1).toDouble();
    final double envelope = math.min(attack, release);
    final double sample = math.sin(2 * math.pi * frequency * t) * envelope * 0.45;
    wav.setInt16(44 + i * 2, (sample * 32767).round(), Endian.little);
  }
  return wav.buffer.asUint8List();
}
