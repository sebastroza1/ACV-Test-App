import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../core/i18n/app_localizations.dart';
import '../domain/alert_test_models.dart';
import '../services/emergency_alarm_platform_service.dart';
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
  final EmergencyAlarmPlatformService _platformAlarm = const EmergencyAlarmPlatformService();
  bool _controllerInitialized = false;
  bool _canPop = false;
  bool _alarmStopped = false;
  int _actionStep = 0;
  Timer? _guidanceTimer;
  Timer? _hapticTimer;
  Timer? _routingTimer;
  Timer? _smsCountdownTimer;
  int _smsCountdownSeconds = 10;
  bool _smsAutoCancelled = false;
  bool _smsAutoSent = false;
  bool _smsSending = false;
  bool _smsStartRequested = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controllerInitialized) return;
    _controllerInitialized = true;
    _controller = AlertTestController(
      input: widget.input,
      locale: Localizations.localeOf(context),
    )..addListener(_refresh);
    if (widget.input.alertKind == AlertKind.cardiovascular) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _startCardiovascularAlarm();
        _startSmsCountdown();
      });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _controller.start());
    }
  }

  @override
  void dispose() {
    _stopCardiovascularAlarm();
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
    _smsCountdownTimer?.cancel();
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

    await WakelockPlus.enable();
    try {
      await _platformAlarm.startEmergencyMode();
    } on PlatformException catch (error) {
      debugPrint('Emergency alarm start failed: ${error.code} ${error.message}');
    }

    _guidanceTimer?.cancel();
    _guidanceTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (mounted && !_alarmStopped) {
        setState(() => _actionStep = (_actionStep + 1) % _cardioActionSteps.length);
        unawaited(_platformAlarm.keepEmergencyModeAlive());
      }
    });

    _routingTimer?.cancel();
    _routingTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!_alarmStopped) {
        unawaited(_platformAlarm.keepEmergencyModeAlive());
      }
    });

    _hapticTimer?.cancel();
    _hapticTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!_alarmStopped) {
        HapticFeedback.heavyImpact();
      }
    });

    HapticFeedback.mediumImpact();
  }

  void _stopCardiovascularAlarm() {
    _alarmStopped = true;
    _guidanceTimer?.cancel();
    _hapticTimer?.cancel();
    _routingTimer?.cancel();
    _smsCountdownTimer?.cancel();
    unawaited(_platformAlarm.stopEmergencyMode());
    unawaited(WakelockPlus.disable());
  }


  void _startSmsCountdown() {
    if (_smsAutoCancelled || _smsAutoSent || _smsSending || _smsStartRequested) return;
    _smsCountdownTimer?.cancel();
    setState(() {
      _smsCountdownSeconds = 10;
    });
    _smsCountdownTimer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted || _smsAutoCancelled || _smsAutoSent || _smsSending) {
        timer.cancel();
        return;
      }
      if (_smsCountdownSeconds <= 1) {
        timer.cancel();
        _sendAutomaticSmsIfNeeded();
        return;
      }
      setState(() => _smsCountdownSeconds -= 1);
    });
  }

  void _cancelAutomaticSms() {
    if (_smsAutoSent || _smsSending) return;
    _smsCountdownTimer?.cancel();
    setState(() {
      _smsAutoCancelled = true;
    });
  }

  Future<void> _sendAutomaticSmsIfNeeded() async {
    if (_smsAutoCancelled || _smsAutoSent || _smsSending || _smsStartRequested) return;
    setState(() {
      _smsSending = true;
      _smsStartRequested = true;
      _smsCountdownSeconds = 0;
    });
    try {
      await _controller.start();
      if (!mounted) return;
      setState(() {
        _smsSending = false;
        _smsAutoSent = true;
      });
    } catch (error) {
      debugPrint('Automatic emergency SMS failed: $error');
      if (!mounted) return;
      setState(() {
        _smsSending = false;
        _smsStartRequested = false;
      });
    }
  }

  String get _smsButtonLabel {
    if (_smsSending) return 'Enviando SMS...';
    if (_smsAutoSent) return 'SMS enviado';
    if (_smsAutoCancelled) return 'SMS cancelado';
    return 'Cancelar SMS ($_smsCountdownSeconds s)';
  }

  String get _smsNoticeText {
    if (_smsSending) return 'Enviando SMS al contacto de emergencia...';
    if (_smsAutoSent) return 'SMS enviado al contacto de emergencia.';
    if (_smsAutoCancelled) return 'SMS automático cancelado.';
    return 'Se enviará un SMS automático en $_smsCountdownSeconds segundos si no lo cancelas.';
  }

  bool get _canCancelSms => !_smsAutoCancelled && !_smsAutoSent && !_smsSending;

  Future<bool> _confirmStopAlarm() async {
    final bool? shouldStop = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('¿Detener alarma?'),
        content: const Text('La alerta seguirá activa hasta que confirmes que deseas detenerla.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Continuar alarma'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Detener alarma'),
          ),
        ],
      ),
    );
    return shouldStop ?? false;
  }

  Future<void> _handleBackAttempt(bool didPop) async {
    if (didPop || _canPop) return;
    if (await _confirmStopAlarm()) _finish();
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
      onPopInvoked: (bool didPop) => unawaited(_handleBackAttempt(didPop)),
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
                    child: _UserEmergencyInfoCard(
                      rows: <_EmergencyInfoRow>[
                        _EmergencyInfoRow(label: l10n.t('alert_user'), value: input.userFullName),
                        if (input.userAgeLabel != null) _EmergencyInfoRow(label: 'Edad', value: input.userAgeLabel!),
                        _EmergencyInfoRow(
                          label: l10n.t('alert_reason'),
                          value: input.reason == 'emergencia detectada'
                              ? l10n.t('alert_default_reason')
                              : input.reason,
                        ),
                        if (input.alertKind == AlertKind.fast) ...<_EmergencyInfoRow>[
                          _EmergencyInfoRow(label: 'Módulos FAST alterados', value: '${input.fastAlertCount ?? 0}/3'),
                          _EmergencyInfoRow(label: 'Face', value: input.faceStatus ?? 'No disponible'),
                          _EmergencyInfoRow(label: 'Arm', value: input.armStatus ?? 'No disponible'),
                          _EmergencyInfoRow(label: 'Speech', value: input.speechStatus ?? 'No disponible'),
                          _EmergencyInfoRow(
                            label: 'Módulos omitidos/inconclusos',
                            value: input.omittedModules.isEmpty ? 'Ninguno' : input.omittedModules.join(', '),
                          ),
                          _EmergencyInfoRow(label: 'Presión arterial', value: input.bloodPressureSummary ?? 'No registrada'),
                          _EmergencyInfoRow(label: 'Pulso', value: input.heartRateSummary ?? 'No registrado'),
                          if (input.profileContext.isNotEmpty)
                            _EmergencyInfoRow(label: 'Contexto de perfil', value: input.profileContext.join(' · ')),
                        ],
                        if (isCardiovascularAlert) ...<_EmergencyInfoRow>[
                          _EmergencyInfoRow(label: 'Fecha/hora', value: _dateTimeLabel(input.createdAt ?? DateTime.now())),
                          _EmergencyInfoRow(label: 'Estado', value: input.cardiovascularStatusLabel ?? 'Alto riesgo cardiovascular'),
                          _EmergencyInfoRow(label: 'Motivo principal', value: input.primaryCardioReason ?? 'Signos vitales alterados'),
                          _EmergencyInfoRow(label: 'Presión arterial', value: input.bloodPressureSummary ?? 'No registrada'),
                          _EmergencyInfoRow(label: 'Pulso', value: input.heartRateSummary ?? 'No registrado'),
                          _EmergencyInfoRow(label: 'Categoría presión', value: input.bloodPressureCategoryLabel ?? 'No registrada'),
                          _EmergencyInfoRow(label: 'Categoría pulso', value: input.heartRateCategoryLabel ?? 'No registrada'),
                          _EmergencyInfoRow(label: 'Antecedentes', value: input.medicalBackgroundSummary ?? 'No registrados'),
                          _EmergencyInfoRow(label: 'Alergias', value: input.allergiesSummary ?? 'No registradas'),
                          _EmergencyInfoRow(label: 'Perfil relevante', value: input.relevantProfileSummary ?? 'No registrado'),
                        ],
                        if (input.userPhone.isNotEmpty) _EmergencyInfoRow(label: l10n.t('alert_user_phone'), value: input.userPhone),
                        _EmergencyInfoRow(label: l10n.t('alert_contact'), value: input.emergencyContactName),
                        _EmergencyInfoRow(label: l10n.t('alert_contact_phone'), value: input.emergencyContactPhone),
                        if (input.relationship.isNotEmpty) _EmergencyInfoRow(label: l10n.t('alert_relationship'), value: input.relationship),
                        _EmergencyInfoRow(label: l10n.t('alert_location'), value: _controller.location.description),
                        _EmergencyInfoRow(label: l10n.t('alert_sms_status'), value: l10n.t(_controller.status.localizationKey)),
                      ],
                    ),
                  ),
                ),
                if (isCardiovascularAlert) ...<Widget>[
                  const SizedBox(height: 14),
                  _ActionGuidanceCard(step: _cardioActionSteps[_actionStep]),
                  const SizedBox(height: 12),
                  _SmsCountdownNotice(text: _smsNoticeText),
                ],
                const SizedBox(height: 24),
                if (isCardiovascularAlert)
                  _EmergencyActionGrid(
                    onSafe: () => unawaited(_confirmStopAlarm().then((bool stop) {
                      if (stop) _finish();
                    })),
                    onCall: () => HapticFeedback.heavyImpact(),
                    smsLabel: _smsButtonLabel,
                    smsEnabled: _canCancelSms,
                    onSms: _cancelAutomaticSms,
                    onStop: () => unawaited(_confirmStopAlarm().then((bool stop) {
                      if (stop) _finish();
                    })),
                  )
                else
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.red.shade900,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(58),
                    ),
                    onPressed: _finish,
                    icon: const Icon(Icons.call_end),
                    label: Text(l10n.t('alert_finish')),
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

class _EmergencyInfoRow {
  const _EmergencyInfoRow({required this.label, required this.value});

  final String label;
  final String value;
}

class _UserEmergencyInfoCard extends StatelessWidget {
  const _UserEmergencyInfoCard({required this.rows});

  final List<_EmergencyInfoRow> rows;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (final _EmergencyInfoRow row in rows) ...<Widget>[
              _EmergencyInfoLine(row: row),
              if (row != rows.last) const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmergencyInfoLine extends StatelessWidget {
  const _EmergencyInfoLine({required this.row});

  final _EmergencyInfoRow row;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          row.label,
          style: const TextStyle(
            color: Color(0xFF35506B),
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 4),
        SelectableText(
          row.value,
          style: const TextStyle(
            color: Color(0xFF111827),
            fontSize: 15,
            fontWeight: FontWeight.w700,
            height: 1.25,
          ),
        ),
      ],
    );
  }
}

class _SmsCountdownNotice extends StatelessWidget {
  const _SmsCountdownNotice({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
      ),
      child: Text(
        text,
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, height: 1.25),
      ),
    );
  }
}

class _EmergencyActionGrid extends StatelessWidget {
  const _EmergencyActionGrid({
    required this.onSafe,
    required this.onCall,
    required this.onSms,
    required this.onStop,
    required this.smsLabel,
    required this.smsEnabled,
  });

  final VoidCallback onSafe;
  final VoidCallback onCall;
  final VoidCallback onSms;
  final VoidCallback onStop;
  final String smsLabel;
  final bool smsEnabled;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: _EmergencyButton(
                label: 'Estoy bien',
                icon: Icons.check_circle_outline,
                color: const Color(0xFF1565C0),
                onPressed: onSafe,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _EmergencyButton(
                label: 'Llamar emergencia',
                icon: Icons.call,
                color: const Color(0xFFD32F2F),
                onPressed: onCall,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: _EmergencyButton(
                label: smsLabel,
                icon: Icons.sms_outlined,
                color: const Color(0xFF455A64),
                onPressed: smsEnabled ? onSms : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _EmergencyButton(
                label: 'Detener alarma',
                icon: Icons.call_end,
                color: const Color(0xFF7F1D1D),
                onPressed: onStop,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _EmergencyButton extends StatelessWidget {
  const _EmergencyButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(58),
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(label, textAlign: TextAlign.center),
      );
}
