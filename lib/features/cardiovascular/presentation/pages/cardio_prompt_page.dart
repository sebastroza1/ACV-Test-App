import 'package:flutter/material.dart';

import '../../domain/entities/cardio_models.dart';
import 'blood_pressure_entry_page.dart';

class CardioPromptPage extends StatelessWidget {
  const CardioPromptPage({super.key, required this.period});
  static const routeName = '/cardio-prompt';
  final CardioMeasurementPeriod period;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Monitoreo cardiovascular')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: <Widget>[
            const Text('Registra tu presión arterial y pulso para este periodo.'),
            const Spacer(),
            FilledButton(
              onPressed: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => BloodPressureEntryPage(period: period, mandatory: true),
                ),
              ),
              child: const Text('Registrar ahora'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Omitir'),
            ),
          ],
        ),
      ),
    );
  }
}
