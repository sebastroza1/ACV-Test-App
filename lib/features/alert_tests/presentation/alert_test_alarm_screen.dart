import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../core/i18n/app_localizations.dart';
import '../domain/alert_test_models.dart';
import '../services/alert_alarm_audio_service.dart';
import '../services/alert_voice_instruction_service.dart';
import '../services/emergency_call_service.dart';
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

class _AlertTestAlarmScreenState extends State<AlertTestAlarmScreen> with WidgetsBindingObserver {
  late final AlertTestController _controller;
  late final AlertAlarmAudioService _audioService;
  late final AlertVoiceInstructionService _voiceService;
  final EmergencyCallService _callService = EmergencyCallService();

  bool _controllerInitialized = false;
  bool _canPop = false;
  bool _alarmActive = false;
  int _smsSecondsRemaining = 10;
  int _actionStep = 0;
  Timer? _smsCountdownTimer;
  Timer? _hapticTimer;
  Timer? _instructionTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _audioService = AlertAlarmAudioService();
    _voiceService = AlertVoiceInstructionService()
      ..onBeforeSpeak = _audioService.softenForVoice
      ..onAfterSpeak = _audioService.restoreAfterVoice;
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controllerInitialized) return;
    _controllerInitialized = true;
    _controller = AlertTestController(
      input: widget.input,
      locale: Localizations.localeOf(context),
    )..addListener(_refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) => _startAlertFlow());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_alarmActive) return;
    if (state == AppLifecycleState.resumed) {
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky));
      unawaited(_audioService.resumeIfNeeded());
      unawaited(_voiceService.resumeIfNeeded(widget.input.alertKind));
    }
    // Sin foreground service Android, el sistema puede pausar procesos en background.
    // No detenemos la alarma aquí: solo se detiene por cancelar/finalizar o dispose.
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _smsCountdownTimer?.cancel();
    _hapticTimer?.cancel();
    _instructionTimer?.cancel();
    unawaited(_audioService.dispose());
    unawaited(_voiceService.dispose());
    unawaited(WakelockPlus.disable());
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    if (_controllerInitialized) {
      _controller
        ..removeListener(_refresh)
        ..dispose();
    }
    super.dispose();
  }

  Future<void> _startAlertFlow() async {
    if (_alarmActive) return;
    _alarmActive = true;
    await WakelockPlus.enable();
    await _audioService.start();
    unawaited(_voiceService.start(widget.input.alertKind));
    _startHaptics();
    _startVisualInstructions();
    _startSmsCountdown();
    unawaited(_controller.start(autoSendSms: false));
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _startSmsCountdown() {
    _smsCountdownTimer?.cancel();
    _smsSecondsRemaining = 10;
    _smsCountdownTimer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted || _controller.isSmsCancelled || _controller.isSmsSent || _controller.isSmsSending) {
        timer.cancel();
        return;
      }
      if (_smsSecondsRemaining <= 1) {
        timer.cancel();
        setState(() => _smsSecondsRemaining = 0);
        unawaited(_controller.sendEmergencySms());
        return;
      }
      setState(() => _smsSecondsRemaining--);
    });
  }

  void _startHaptics() {
    _hapticTimer?.cancel();
    HapticFeedback.mediumImpact();
    _hapticTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (_alarmActive) HapticFeedback.heavyImpact();
    });
  }

  void _startVisualInstructions() {
    _instructionTimer?.cancel();
    _instructionTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (mounted && _alarmActive) {
        setState(() => _actionStep = (_actionStep + 1) % _actionSteps.length);
      }
    });
  }

  void _cancelSms() {
    _smsCountdownTimer?.cancel();
    _controller.cancelPendingSms();
  }

  Future<void> _cancelAlarm({bool closeScreen = true}) async {
    if (_smsCountdownTimer?.isActive ?? false) {
      _cancelSms();
    }
    await _stopAlarmEffects();
    _controller.finish();
    if (!mounted) return;
    setState(() => _canPop = true);
    if (closeScreen) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _callSamu() async {
    await _stopAlarmEffects();
    if (!mounted) return;
    await _callService.openSamuDialer();
  }

  Future<void> _stopAlarmEffects() async {
    _alarmActive = false;
    _hapticTimer?.cancel();
    _instructionTimer?.cancel();
    await _voiceService.stop();
    await _audioService.stop();
    await WakelockPlus.disable();
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  @override
  Widget build(BuildContext context) {
    final AlertTestInput input = widget.input;
    final bool isFast = input.alertKind == AlertKind.fast;
    final bool isCardiovascular = input.alertKind == AlertKind.cardiovascular;
    final String subtitle = isFast
        ? 'Posible sospecha de ACV'
        : isCardiovascular
            ? 'Alerta cardiovascular'
            : 'Emergencia detectada';

    return PopScope(
      canPop: _canPop,
      child: Scaffold(
        backgroundColor: const Color(0xFF450A0A),
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[Color(0xFF7F1D1D), Color(0xFF450A0A)],
            ),
          ),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _HeroHeader(subtitle: subtitle),
                  const SizedBox(height: 16),
                  _PrimaryActions(
                    smsLabel: _smsActionLabel(),
                    canCancelSms: _canCancelSms,
                    onCallSamu: _callSamu,
                    onCancelSms: _cancelSms,
                    onCancelAlarm: () => unawaited(_cancelAlarm()),
                  ),
                  const SizedBox(height: 16),
                  _ActionGuidanceCard(step: _actionSteps[_actionStep]),
                  const SizedBox(height: 16),
                  _InfoCard(
                    title: 'Datos de la persona',
                    icon: Icons.person_rounded,
                    details: <_DetailData>[
                      _DetailData('Nombre', input.userFullName),
                      if (input.userAgeLabel != null) _DetailData('Edad', input.userAgeLabel!),
                      _DetailData('Teléfono', input.userPhone.isEmpty ? 'No registrado' : input.userPhone),
                      _DetailData('Antecedentes', input.medicalBackgroundSummary ?? 'No registrados'),
                      _DetailData('Alergias', input.allergiesSummary ?? 'No registradas'),
                      _DetailData('Información relevante', input.relevantProfileSummary ?? 'No registrada'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _InfoCard(
                    title: 'Datos de emergencia',
                    icon: Icons.contact_phone_rounded,
                    details: <_DetailData>[
                      _DetailData('Contacto', input.emergencyContactName),
                      _DetailData('Relación', input.relationship.isEmpty ? 'No registrada' : input.relationship),
                      _DetailData('Teléfono contacto', input.emergencyContactPhone),
                      _DetailData('Estado SMS', _smsStatusLabel()),
                      _DetailData('Ubicación', _locationLabel()),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _InfoCard(
                    title: isFast ? 'Datos clínicos FAST' : 'Datos clínicos del evento',
                    icon: isFast ? Icons.psychology_alt_rounded : Icons.monitor_heart_rounded,
                    details: _clinicalDetails(input),
                  ),
                  const SizedBox(height: 12),
                  const _TechnicalLimitsNote(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  bool get _canCancelSms => !_controller.isSmsCancelled && !_controller.isSmsSent && !_controller.isSmsSending && _smsSecondsRemaining > 0;

  String _smsActionLabel() {
    if (_controller.isSmsCancelled) return 'SMS cancelado';
    if (_controller.isSmsSent) return 'SMS enviado';
    if (_controller.isSmsSending) return 'Enviando SMS…';
    return 'Cancelar SMS ($_smsSecondsRemaining s)';
  }

  String _smsStatusLabel() {
    if (_controller.isSmsCancelled) return 'Cancelado por el usuario';
    if (_controller.isSmsSent) return 'Enviado correctamente';
    if (_controller.isSmsSending) return 'Enviando al contacto de emergencia';
    if (_smsSecondsRemaining > 0) return 'Pendiente: se enviará en $_smsSecondsRemaining segundos';
    final AppLocalizations l10n = AppLocalizations.of(context);
    return l10n.t(_controller.status.localizationKey);
  }

  String _locationLabel() {
    if (!_controller.isLocationPrepared && _controller.status == AlertTestStatus.gettingLocation) {
      return 'Obteniendo ubicación…';
    }
    if (!_controller.isLocationPrepared) return 'Obteniendo ubicación…';
    return _controller.location.description;
  }

  List<_DetailData> _clinicalDetails(AlertTestInput input) {
    if (input.alertKind == AlertKind.fast) {
      return <_DetailData>[
        _DetailData('Motivo', input.reason),
        _DetailData('Módulos alterados', '${input.fastAlertCount ?? 0}/3'),
        _DetailData('Face', input.faceStatus ?? 'No disponible'),
        _DetailData('Arm', input.armStatus ?? 'No disponible'),
        _DetailData('Speech', input.speechStatus ?? 'No disponible'),
        _DetailData('Omitidos/inconclusos', input.omittedModules.isEmpty ? 'Ninguno' : input.omittedModules.join(', ')),
        _DetailData('Presión arterial', input.bloodPressureSummary ?? 'No registrada'),
        _DetailData('Pulso', input.heartRateSummary ?? 'No registrado'),
        if (input.profileContext.isNotEmpty) _DetailData('Contexto de perfil', input.profileContext.join(' · ')),
      ];
    }
    return <_DetailData>[
      _DetailData('Motivo', input.reason),
      _DetailData('Presión arterial', input.bloodPressureSummary ?? 'No registrada'),
      _DetailData('Pulso', input.heartRateSummary ?? 'No registrado'),
      _DetailData('Estado', input.cardiovascularStatusLabel ?? 'No especificado'),
      _DetailData('Motivo principal', input.primaryCardioReason ?? 'Signos vitales alterados'),
      _DetailData('Categoría presión', input.bloodPressureCategoryLabel ?? 'No registrada'),
      _DetailData('Categoría pulso', input.heartRateCategoryLabel ?? 'No registrada'),
      _DetailData('Contexto edad/reglas', input.cardioAgeContextSummary ?? input.cardioRuleSetSummary ?? 'No registrado'),
      if (input.profileContext.isNotEmpty) _DetailData('Contexto de perfil', input.profileContext.join(' · ')),
    ];
  }
}

const List<String> _actionSteps = <String>[
  'Verifica si la persona responde y mantén la calma.',
  'Si hay dificultad para hablar, caída facial o debilidad en un brazo, llama al 131.',
  'Permanece con la persona y observa la hora de inicio de los síntomas.',
  'No entregues comida, bebida o medicamentos sin indicación profesional.',
  'El SMS se enviará al contacto registrado si no lo cancelas.',
];

class _HeroHeader extends StatelessWidget {
  const _HeroHeader({required this.subtitle});

  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
      ),
      child: const Column(
        children: <Widget>[
          Icon(Icons.emergency_share_rounded, color: Colors.white, size: 54),
          SizedBox(height: 10),
          Text(
            'POSIBLE EMERGENCIA',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontSize: 29, fontWeight: FontWeight.w900, letterSpacing: 0.4),
          ),
          SizedBox(height: 8),
        ],
      ),
    ).withSubtitle(subtitle);
  }
}

extension on Widget {
  Widget withSubtitle(String subtitle) {
    return Stack(
      children: <Widget>[
        this,
        Positioned(
          left: 16,
          right: 16,
          bottom: 18,
          child: Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _PrimaryActions extends StatelessWidget {
  const _PrimaryActions({
    required this.smsLabel,
    required this.canCancelSms,
    required this.onCallSamu,
    required this.onCancelSms,
    required this.onCancelAlarm,
  });

  final String smsLabel;
  final bool canCancelSms;
  final VoidCallback onCallSamu;
  final VoidCallback onCancelSms;
  final VoidCallback onCancelAlarm;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          FilledButton.icon(
            onPressed: onCallSamu,
            icon: const Icon(Icons.phone_in_talk_rounded),
            label: const Text('Llamar 131 SAMU'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(62),
              textStyle: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: canCancelSms ? onCancelSms : null,
            icon: Icon(canCancelSms ? Icons.sms_failed_rounded : Icons.sms_rounded),
            label: Text(smsLabel),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: onCancelAlarm,
            icon: const Icon(Icons.notifications_off_rounded),
            label: const Text('Cancelar alarma'),
            style: TextButton.styleFrom(foregroundColor: const Color(0xFF991B1B), minimumSize: const Size.fromHeight(50)),
          ),
        ],
      ),
    );
  }
}

class _ActionGuidanceCard extends StatelessWidget {
  const _ActionGuidanceCard({required this.step});

  final String step;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFF97316)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(Icons.health_and_safety_rounded, color: Color(0xFFC2410C)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text('Qué hacer ahora', style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF7C2D12))),
                const SizedBox(height: 6),
                Text(step, style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF7C2D12))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.icon, required this.details});

  final String title;
  final IconData icon;
  final List<_DetailData> details;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, color: const Color(0xFF991B1B)),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900))),
            ],
          ),
          const SizedBox(height: 12),
          ...details.map((_) => _DetailRow(data: _)),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: <BoxShadow>[
          BoxShadow(color: Colors.black.withValues(alpha: 0.16), blurRadius: 18, offset: const Offset(0, 10)),
        ],
      ),
      child: child,
    );
  }
}

class _DetailData {
  const _DetailData(this.label, this.value);
  final String label;
  final String value;
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.data});

  final _DetailData data;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(data.label, style: const TextStyle(color: Color(0xFF6B7280), fontWeight: FontWeight.w700, fontSize: 12)),
          const SizedBox(height: 2),
          Text(data.value, style: const TextStyle(color: Color(0xFF111827), fontWeight: FontWeight.w600, fontSize: 15)),
        ],
      ),
    );
  }
}

class _TechnicalLimitsNote extends StatelessWidget {
  const _TechnicalLimitsNote();

  @override
  Widget build(BuildContext context) {
    return Text(
      'Nota técnica: Android puede permitir mostrar barras del sistema con gestos y no garantiza salida por bocinas si hay audífonos o Bluetooth conectados.',
      textAlign: TextAlign.center,
      style: TextStyle(color: Colors.white.withValues(alpha: 0.76), fontSize: 12),
    );
  }
}
