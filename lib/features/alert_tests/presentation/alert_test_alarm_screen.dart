import 'package:flutter/material.dart';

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
  bool _controllerInitialized = false;
  bool _canPop = false;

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
  }

  @override
  void dispose() {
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
    _controller.finish();
    setState(() => _canPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.of(context).pop();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AlertTestInput input = widget.input;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool isCardiovascularAlert = input.alertKind == AlertKind.cardiovascular;
    final String title = isCardiovascularAlert ? 'ALERTA CARDIOVASCULAR' : l10n.t('alert_title');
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
                const Icon(
                  Icons.notifications_active,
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
                  l10n.t('alert_notification_sent'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 24),
                Flexible(
                  child: SingleChildScrollView(
                    child: Card(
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
                              _Detail(label: 'Presión arterial', value: input.bloodPressureSummary ?? 'No registrada'),
                              _Detail(label: 'Pulso', value: input.heartRateSummary ?? 'No registrado'),
                              _Detail(label: 'Estado cardiovascular', value: input.cardiovascularStatusLabel ?? 'No especificado'),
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
