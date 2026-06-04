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
  late final AlertTestController _controller;
  bool _canPop = false;

  @override
  void initState() {
    super.initState();
    _controller = AlertTestController(
      input: widget.input,
    )..addListener(_refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.start());
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_refresh)
      ..dispose();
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
                  l10n.t('alert_emergency_title'),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.t('alert_emergency_message'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70),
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
                            _Detail(label: l10n.t('alert_reason'), value: input.reason),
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
                              value: l10n.t(_statusLocalizationKey(_controller.status)),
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


String _statusLocalizationKey(AlertTestStatus status) => switch (status) {
  AlertTestStatus.preparing => 'alert_status_preparing',
  AlertTestStatus.requestingPermissions => 'alert_status_requesting_permissions',
  AlertTestStatus.gettingLocation => 'alert_status_getting_location',
  AlertTestStatus.locationPermissionDenied => 'alert_status_location_permission_denied',
  AlertTestStatus.sendingSms => 'alert_status_sending_sms',
  AlertTestStatus.smsSent => 'alert_status_sms_sent',
  AlertTestStatus.smsPermissionDenied => 'alert_status_sms_permission_denied',
  AlertTestStatus.smsError => 'alert_status_sms_error',
  AlertTestStatus.iosUnavailable => 'alert_status_ios_unavailable',
  AlertTestStatus.finished => 'alert_status_finished',
};
