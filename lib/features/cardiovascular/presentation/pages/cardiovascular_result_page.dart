import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../face_test/presentation/pages/face_test_page.dart';
import '../../domain/entities/cardio_models.dart';

class CardiovascularResultPage extends StatelessWidget {
  const CardiovascularResultPage({super.key, required this.measurement});
  static const routeName = '/cardio-result';
  final CardioMeasurement measurement;

  @override
  Widget build(BuildContext context) {
    final highRisk = measurement.fastRecommended || measurement.cardiovascularStatus == CardiovascularStatus.highRisk;
    return Scaffold(
      appBar: AppBar(title: const Text('Resultado cardiovascular')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Estado: ${highRisk ? 'riesgo máximo' : measurement.cardiovascularStatus.name}'),
          const SizedBox(height: 12),
          Text(highRisk
              ? 'Se detectó una alteración cardiovascular importante. La medición fue guardada y se recomienda realizar el test FAST ahora.'
              : 'Registro dentro de rango esperado. Tu medición fue guardada correctamente.'),
          const SizedBox(height: 16),
          const Text('Este registro no diagnostica un ACV, hipertensión ni una enfermedad cardiaca. Sirve como monitoreo preventivo y puede activar el test FAST ante valores alterados.'),
          const Spacer(),
          FilledButton(
            onPressed: () {
              debugPrint('cardio_fast_started_from_cardio');
              Navigator.pushNamed(context, FaceTestPage.routeName);
            },
            child: Text(highRisk ? 'Realizar test FAST ahora' : 'Realizar FAST de todos modos'),
          ),
        ]),
      ),
    );
  }
}
