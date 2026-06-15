import 'package:acv_test_app/features/face_test/data/processors/hybrid_face_analyzer.dart';
import 'package:acv_test_app/features/face_test/domain/entities/face_assessment.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  HybridFaceMeasurement measurement({
    required double droop,
    double central = 0.95,
    double geometry = 0.5,
  }) {
    return HybridFaceMeasurement(
      geometricScore: geometry,
      modelDroop: droop,
      droopFinal: droop,
      modelCentral: central,
      centralFinal: central,
      estimatedSide: 'No claro',
    );
  }

  test('central model cannot decide below the droop gate', () {
    final HybridFaceResult result = HybridFaceAnalyzer.summarize(
      List<HybridFaceMeasurement>.filled(12, measurement(droop: 0.44)),
    );

    expect(result.centralFinal, 0);
    expect(result.resultadoTexto, 'REPETIR');
  });

  test('high suspicion requires both facial droop and central support', () {
    final HybridFaceResult result = HybridFaceAnalyzer.summarize(
      List<HybridFaceMeasurement>.filled(
        12,
        measurement(droop: 0.68, central: 0.90),
      ),
    );

    expect(result.resultadoTexto, 'SOSPECHA ALTA');
    expect(result.mensajeResultado, contains('No corresponde a diagnóstico médico'));
  });

  test('result thresholds match the hybrid Python flow', () {
    expect(
      HybridFaceAnalyzer.summarize(<HybridFaceMeasurement>[measurement(droop: 0.20)])
          .resultadoTexto,
      'FACE NEGATIVO',
    );
    expect(
      HybridFaceAnalyzer.summarize(<HybridFaceMeasurement>[measurement(droop: 0.50, central: 0.2)])
          .resultadoTexto,
      'FACE SOSPECHOSO',
    );
    expect(
      HybridFaceAnalyzer.summarize(<HybridFaceMeasurement>[measurement(droop: 0.70, central: 0.2)])
          .resultadoTexto,
      'FACE POSITIVO',
    );
  });
}
