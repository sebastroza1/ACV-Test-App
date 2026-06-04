import 'package:flutter/material.dart';

import '../domain/alert_test_models.dart';
import 'alert_test_controller.dart';

class AlertTestAlarmScreen extends StatefulWidget {
  const AlertTestAlarmScreen({
    required this.input,
    required this.sendSms,
    super.key,
  });

  final AlertTestInput input;
  final bool sendSms;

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
      sendSms: widget.sendSms,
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
                const Text(
                  'ALERTA DE EMERGENCIA',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Se detectó una posible emergencia y se notificó al contacto registrado.',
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
                            _Detail(label: 'Usuario', value: input.userFullName),
                            _Detail(label: 'Motivo', value: input.reason),
                            if (input.userPhone.isNotEmpty)
                              _Detail(
                                label: 'Teléfono del usuario',
                                value: input.userPhone,
                              ),
                            _Detail(
                              label: 'Contacto',
                              value: input.emergencyContactName,
                            ),
                            _Detail(
                              label: 'Teléfono del contacto',
                              value: input.emergencyContactPhone,
                            ),
                            if (input.relationship.isNotEmpty)
                              _Detail(
                                label: 'Relación',
                                value: input.relationship,
                              ),
                            _Detail(
                              label: 'Ubicación',
                              value: _controller.location.description,
                            ),
                            _Detail(
                              label: 'Estado SMS',
                              value: _controller.status.label,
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
                  label: const Text('Finalizar alerta'),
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
