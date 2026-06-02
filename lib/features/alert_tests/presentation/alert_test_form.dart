import 'package:flutter/material.dart';

import '../domain/alert_test_models.dart';
import 'alert_test_alarm_screen.dart';

class AlertTestForm extends StatefulWidget {
  const AlertTestForm({super.key});

  @override
  State<AlertTestForm> createState() => _AlertTestFormState();
}

class _AlertTestFormState extends State<AlertTestForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _userFirstName = TextEditingController();
  final TextEditingController _userLastName = TextEditingController();
  final TextEditingController _userPhone = TextEditingController();
  final TextEditingController _contactName = TextEditingController();
  final TextEditingController _contactPhone = TextEditingController();
  final TextEditingController _relationship = TextEditingController();
  bool _hasConsent = false;

  @override
  void dispose() {
    _userFirstName.dispose();
    _userLastName.dispose();
    _userPhone.dispose();
    _contactName.dispose();
    _contactPhone.dispose();
    _relationship.dispose();
    super.dispose();
  }

  void _openAlarm({required bool sendSms}) {
    if (sendSms && (!_formKey.currentState!.validate() || !_hasConsent)) {
      if (!_hasConsent) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Activa el consentimiento para enviar el SMS de prueba.')),
        );
      }
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => AlertTestAlarmScreen(input: _buildInput(), sendSms: sendSms),
      ),
    );
  }

  AlertTestInput _buildInput() => AlertTestInput(
        userFirstName: _userFirstName.text.trim(),
        userLastName: _userLastName.text.trim(),
        userPhone: _userPhone.text.trim(),
        emergencyContactName: _contactName.text.trim(),
        emergencyContactPhone: _contactPhone.text.trim(),
        relationship: _relationship.text.trim(),
        hasSmsConsent: _hasConsent,
      );

  String? _required(String? value) => value == null || value.trim().isEmpty ? 'Campo obligatorio' : null;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text('Pruebas de alertas', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              const Text('Datos temporales: no modifican tu perfil real.'),
              const SizedBox(height: 16),
              const Text('Información personal temporal', style: TextStyle(fontWeight: FontWeight.bold)),
              _field(controller: _userFirstName, label: 'Nombre del usuario', validator: _required),
              _field(controller: _userLastName, label: 'Apellido del usuario', validator: _required),
              _field(controller: _userPhone, label: 'Teléfono del usuario (opcional)', phone: true),
              const SizedBox(height: 12),
              const Text('Contacto de emergencia temporal', style: TextStyle(fontWeight: FontWeight.bold)),
              _field(controller: _contactName, label: 'Nombre del contacto', validator: _required),
              _field(controller: _contactPhone, label: 'Teléfono del contacto', validator: _required, phone: true),
              _field(controller: _relationship, label: 'Relación con el usuario (opcional)'),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _hasConsent,
                title: const Text('Autorizo el envío de un SMS de prueba a este contacto de emergencia.'),
                onChanged: (bool? value) => setState(() => _hasConsent = value ?? false),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () => _openAlarm(sendSms: true),
                icon: const Icon(Icons.sms_outlined),
                label: const Text('Probar alerta SMS'),
              ),
              TextButton.icon(
                onPressed: () => _openAlarm(sendSms: false),
                icon: const Icon(Icons.notifications_active_outlined),
                label: const Text('Mostrar alarma de prueba'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    String? Function(String?)? validator,
    bool phone = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: TextFormField(
        controller: controller,
        validator: validator,
        keyboardType: phone ? TextInputType.phone : TextInputType.text,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      ),
    );
  }
}
