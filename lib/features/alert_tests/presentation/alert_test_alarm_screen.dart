import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/i18n/app_localizations.dart';

import '../domain/alert_test_models.dart';
import 'alert_test_controller.dart';

class AlertTestAlarmScreen extends StatefulWidget {
  const AlertTestAlarmScreen({
    required this.input,
    super.key,
  });

  final AlertTestInput input;

  @override
  State<AlertTestAlarmScreen> createState() => _AlertTestAlarmScreenState();
}

class _AlertTestAlarmScreenState extends State<AlertTestAlarmScreen> {
  late AlertTestController _controller;
  final AudioPlayer _alarmPlayer = AudioPlayer(playerId: 'cardio_alarm_player');
  final Uint8List _alarmTone = _buildAlarmToneWavBytes();
  bool _controllerInitialized = false;
  bool _canPop = false;
  bool _alarmStopped = false;
  int _actionStep = 0;
  Timer? _volumeTimer;
  Timer? _instructionTimer;
  Timer? _hapticTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controllerInitialized) return;
    _controllerInitialized = true;
    _controller = AlertTestController(
      input: widget.input,
      locale: Localizations.localeOf(context),
    )..addListener(_refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.start());
    if (widget.input.alertKind == AlertKind.cardiovascular) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _startCardiovascularAlarm());
    }
  }

  @override
  void dispose() {
    _stopCardiovascularAlarm();
    _alarmPlayer.dispose();
    if (_controllerInitialized) {
      _controller
        ..removeListener(_refresh)
        ..dispose();
    }
    super.dispose();
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  void _finish() {
    _stopCardiovascularAlarm();
    _controller.finish();
    setState(() => _canPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.of(context).pop();
      }
    });
  }

  Future<void> _startCardiovascularAlarm() async {
    if (_alarmStopped) return;
    await _alarmPlayer.setReleaseMode(ReleaseMode.loop);
    await _alarmPlayer.play(BytesSource(_alarmTone), volume: 0.25);
    _volumeTimer?.cancel();
    _volumeTimer = Timer.periodic(const Duration(seconds: 5), (Timer timer) {
      if (_alarmStopped) {
        timer.cancel();
        return;
      }
      final double nextVolume = switch (timer.tick) {
        1 => 0.55,
        _ => 0.9,
      };
      _alarmPlayer.setVolume(nextVolume);
      if (timer.tick >= 2) timer.cancel();
    });
    _instructionTimer?.cancel();
    _instructionTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (mounted && !_alarmStopped) {
        setState(() => _actionStep = (_actionStep + 1) % _cardioActionSteps.length);
      }
    });
    _hapticTimer?.cancel();
    _hapticTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!_alarmStopped) HapticFeedback.heavyImpact();
    });
    HapticFeedback.mediumImpact();
  }

  void _stopCardiovascularAlarm() {
    _alarmStopped = true;
    _volumeTimer?.cancel();
    _instructionTimer?.cancel();
    _hapticTimer?.cancel();
    unawaited(_alarmPlayer.stop());
  }

  @override
  Widget build(BuildContext context) {
    final AlertTestInput input = widget.input;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool isCardiovascularAlert = input.alertKind == AlertKind.cardiovascular;
    final String title = isCardiovascularAlert ? 'ALERTA CARDIOVASCULAR' : l10n.t('alert_title');
    final String subtitle = isCardiovascularAlert
        ? 'Se detectaron signos vitales en estado de alto riesgo.'
        : l10n.t('alert_notification_sent');
    return PopScope(
      canPop: _canPop,
      child: Scaffold(
        backgroundColor: const Color(0xFF7F1D1D),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: <Widget>[
                const Spacer(),
                Icon(
                  isCardiovascularAlert ? Icons.monitor_heart_rounded : Icons.notifications_active,
                  size: 88,
                  color: Colors.white,
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 24),
                Flexible(
                  child: SingleChildScrollView(
                    child: Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            _Detail(label: l10n.t('alert_user'), value: input.userFullName),
                            if (input.userAgeLabel != null)
                              _Detail(label: 'Edad', value: input.userAgeLabel!),
                            _Detail(
                              label: l10n.t('alert_reason'),
                              value: input.reason == 'emergencia detectada'
                                  ? l10n.t('alert_default_reason')
                                  : input.reason,
                            ),
                            if (input.alertKind == AlertKind.fast) ...<Widget>[
                              _Detail(label: 'Módulos FAST alterados', value: '${input.fastAlertCount ?? 0}/3'),
                              _Detail(label: 'Face', value: input.faceStatus ?? 'No disponible'),
                              _Detail(label: 'Arm', value: input.armStatus ?? 'No disponible'),
                              _Detail(label: 'Speech', value: input.speechStatus ?? 'No disponible'),
                              _Detail(
                                label: 'Módulos omitidos/inconclusos',
                                value: input.omittedModules.isEmpty ? 'Ninguno' : input.omittedModules.join(', '),
                              ),
                              _Detail(label: 'Presión arterial', value: input.bloodPressureSummary ?? 'No registrada'),
                              _Detail(label: 'Pulso', value: input.heartRateSummary ?? 'No registrado'),
                              if (input.profileContext.isNotEmpty)
                                _Detail(label: 'Contexto de perfil', value: input.profileContext.join(' · ')),
                            ],
                            if (isCardiovascularAlert) ...<Widget>[
                              _Detail(label: 'Fecha/hora', value: _dateTimeLabel(input.createdAt ?? DateTime.now())),
                              _Detail(label: 'Estado', value: input.cardiovascularStatusLabel ?? 'Alto riesgo cardiovascular'),
                              _Detail(label: 'Motivo principal', value: input.primaryCardioReason ?? 'Signos vitales alterados'),
                              _Detail(label: 'Presión arterial', value: input.bloodPressureSummary ?? 'No registrada'),
                              _Detail(label: 'Pulso', value: input.heartRateSummary ?? 'No registrado'),
                              _Detail(label: 'Categoría presión', value: input.bloodPressureCategoryLabel ?? 'No registrada'),
                              _Detail(label: 'Categoría pulso', value: input.heartRateCategoryLabel ?? 'No registrada'),
                              _Detail(label: 'Antecedentes', value: input.medicalBackgroundSummary ?? 'No registrados'),
                              _Detail(label: 'Alergias', value: input.allergiesSummary ?? 'No registradas'),
                              _Detail(label: 'Perfil relevante', value: input.relevantProfileSummary ?? 'No registrado'),
                            ],
                            if (input.userPhone.isNotEmpty)
                              _Detail(
                                label: l10n.t('alert_user_phone'),
                                value: input.userPhone,
                              ),
                            _Detail(
                              label: l10n.t('alert_contact'),
                              value: input.emergencyContactName,
                            ),
                            _Detail(
                              label: l10n.t('alert_contact_phone'),
                              value: input.emergencyContactPhone,
                            ),
                            if (input.relationship.isNotEmpty)
                              _Detail(
                                label: l10n.t('alert_relationship'),
                                value: input.relationship,
                              ),
                            _Detail(
                              label: l10n.t('alert_location'),
                              value: _controller.location.description,
                            ),
                            _Detail(
                              label: l10n.t('alert_sms_status'),
                              value: l10n.t(_controller.status.localizationKey),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (isCardiovascularAlert) ...<Widget>[
                  const SizedBox(height: 14),
                  _ActionGuidanceCard(step: _cardioActionSteps[_actionStep]),
                ],
                const SizedBox(height: 24),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.red.shade900,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(58),
                  ),
                  onPressed: _finish,
                  icon: const Icon(Icons.call_end),
                  label: Text(isCardiovascularAlert ? 'Detener alarma' : l10n.t('alert_finish')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _dateTimeLabel(DateTime value) {
  String twoDigits(int number) => number.toString().padLeft(2, '0');
  return '${twoDigits(value.day)}/${twoDigits(value.month)}/${value.year} '
      '${twoDigits(value.hour)}:${twoDigits(value.minute)}';
}

const List<String> _cardioActionSteps = <String>[
  'Paso 1: verifica si el usuario responde y mantén la calma.',
  'Paso 2: si hay dolor de pecho, desmayo, dificultad para respirar o síntomas neurológicos súbitos, llama al 131.',
  'Paso 3: contacta al usuario o a su acompañante de inmediato.',
  'Paso 4: si está consciente y en reposo, repite la medición.',
  'Paso 5: no ignores una frecuencia cardíaca muy baja o muy alta si hay síntomas.',
];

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
    final double sample = math.sin(2 * math.pi * frequency * t) * envelope * 0.35;
    wav.setInt16(44 + i * 2, (sample * 32767).round(), Endian.little);
  }
  return wav.buffer.asUint8List();
}

class _ActionGuidanceCard extends StatelessWidget {
  const _ActionGuidanceCard({required this.step});

  final String step;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      child: Container(
        key: ValueKey<String>(step),
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'Qué hacer ahora',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(step, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text('$label: $value'),
    );
  }
}
