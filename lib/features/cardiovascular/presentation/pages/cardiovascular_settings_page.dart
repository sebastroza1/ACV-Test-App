import 'package:flutter/material.dart';

import '../../../../core/di/injection_container.dart';
import '../../data/services/cardio_notification_service.dart';
import '../../domain/entities/cardio_models.dart';
import '../../domain/repositories/cardio_repository.dart';

class CardiovascularSettingsPage extends StatefulWidget {
  const CardiovascularSettingsPage({super.key});
  static const routeName = '/cardio-settings';

  @override
  State<CardiovascularSettingsPage> createState() => _CardiovascularSettingsPageState();
}

class _CardiovascularSettingsPageState extends State<CardiovascularSettingsPage> {
  late CardioSettings _settings;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    _settings = await getIt<CardioRepository>().loadSettings();
    setState(() => _loading = false);
  }

  Future<void> _pickTime({required bool morning}) async {
    final current = TimeOfDay(
      hour: morning ? _settings.morningHour : _settings.eveningHour,
      minute: morning ? _settings.morningMinute : _settings.eveningMinute,
    );
    final picked = await showTimePicker(context: context, initialTime: current);
    if (picked == null) return;
    setState(() {
      _settings = CardioSettings(
        remindersEnabled: _settings.remindersEnabled,
        morningHour: morning ? picked.hour : _settings.morningHour,
        morningMinute: morning ? picked.minute : _settings.morningMinute,
        eveningHour: morning ? _settings.eveningHour : picked.hour,
        eveningMinute: morning ? _settings.eveningMinute : picked.minute,
        permissionDenied: _settings.permissionDenied,
      );
    });
  }

  Future<void> _save() async {
    await getIt<CardioRepository>().saveSettings(_settings);
    await getIt<CardioNotificationService>().scheduleDaily(_settings);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Configuración guardada')));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return Scaffold(
      appBar: AppBar(title: const Text('Configuración cardiovascular')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SwitchListTile(
            value: _settings.remindersEnabled,
            title: const Text('Activar recordatorios'),
            onChanged: (v) => setState(() => _settings = CardioSettings(
              remindersEnabled: v,
              morningHour: _settings.morningHour,
              morningMinute: _settings.morningMinute,
              eveningHour: _settings.eveningHour,
              eveningMinute: _settings.eveningMinute,
              permissionDenied: _settings.permissionDenied,
            )),
          ),
          ListTile(title: const Text('Hora mañana'), subtitle: Text('${_settings.morningHour.toString().padLeft(2, '0')}:${_settings.morningMinute.toString().padLeft(2, '0')}'), onTap: () => _pickTime(morning: true)),
          ListTile(title: const Text('Hora tarde/noche'), subtitle: Text('${_settings.eveningHour.toString().padLeft(2, '0')}:${_settings.eveningMinute.toString().padLeft(2, '0')}'), onTap: () => _pickTime(morning: false)),
          if (_settings.permissionDenied) const Text('Permiso de notificaciones denegado'),
          const Spacer(),
          FilledButton(onPressed: _save, child: const Text('Guardar')),
        ]),
      ),
    );
  }
}
