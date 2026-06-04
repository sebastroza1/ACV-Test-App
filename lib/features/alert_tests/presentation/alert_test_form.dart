import 'package:flutter/material.dart';

import '../../../core/di/injection_container.dart';
import '../../user_profile/domain/entities/user_profile.dart';
import '../../user_profile/domain/repositories/user_profile_repository.dart';
import '../domain/alert_test_models.dart';
import 'alert_test_alarm_screen.dart';

class AlertTestForm extends StatefulWidget {
  const AlertTestForm({super.key});

  @override
  State<AlertTestForm> createState() => _AlertTestFormState();
}

class _AlertTestFormState extends State<AlertTestForm> {
  UserProfile? _profile;
  bool _isLoading = true;
  bool _hasConsent = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<UserProfile?> _loadProfile() async {
    UserProfile? profile;
    try {
      profile = await getIt<UserProfileRepository>().getProfile();
    } catch (_) {
      profile = null;
    }
    if (mounted) {
      setState(() {
        _profile = profile;
        _isLoading = false;
      });
    }
    return profile;
  }

  Future<void> _openAlarm({required bool sendSms}) async {
    final UserProfile? profile = await _loadProfile();
    if (!mounted) {
      return;
    }
    if (profile == null || profile.emergencyContacts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Agrega un contacto de emergencia en tu perfil para probar alertas.')),
      );
      return;
    }
    if (sendSms && !_hasConsent) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Activa el consentimiento para enviar el SMS de prueba.')),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => AlertTestAlarmScreen(input: _buildInput(profile), sendSms: sendSms),
      ),
    );
  }

  AlertTestInput _buildInput(UserProfile profile) {
    final EmergencyContact contact = profile.emergencyContacts.first;
    return AlertTestInput(
      userFirstName: profile.firstName,
      userLastName: profile.lastName,
      userPhone: profile.phoneNumber ?? '',
      emergencyContactName: contact.name,
      emergencyContactPhone: contact.phoneNumber,
      relationship: contact.relationship ?? '',
      hasSmsConsent: _hasConsent,
    );
  }

  @override
  Widget build(BuildContext context) {
    final UserProfile? profile = _profile;
    final EmergencyContact? contact =
        profile == null || profile.emergencyContacts.isEmpty ? null : profile.emergencyContacts.first;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('Pruebas de alertas', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            const Text('La prueba usa los datos guardados en tu perfil.'),
            const SizedBox(height: 16),
            if (_isLoading)
              const Center(child: CircularProgressIndicator())
            else if (profile == null || contact == null)
              const Text('Completa tu perfil y agrega un contacto de emergencia para habilitar esta prueba.')
            else ...<Widget>[
              _Detail(label: 'Usuario', value: profile.fullName),
              if ((profile.phoneNumber ?? '').isNotEmpty)
                _Detail(label: 'Teléfono del usuario', value: profile.phoneNumber!),
              _Detail(label: 'Contacto de emergencia', value: contact.name),
              _Detail(label: 'Teléfono del contacto', value: contact.phoneNumber),
              if ((contact.relationship ?? '').isNotEmpty)
                _Detail(label: 'Relación', value: contact.relationship!),
            ],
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
      padding: const EdgeInsets.only(bottom: 4),
      child: Text('$label: $value'),
    );
  }
}
