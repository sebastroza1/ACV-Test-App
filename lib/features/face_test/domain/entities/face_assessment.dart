import 'package:equatable/equatable.dart';

class HybridFaceMeasurement extends Equatable {
  const HybridFaceMeasurement({
    required this.geometricScore,
    required this.modelDroop,
    required this.droopFinal,
    required this.modelCentral,
    required this.centralFinal,
    required this.estimatedSide,
  });

  final double geometricScore;
  final double modelDroop;
  final double droopFinal;
  final double modelCentral;
  final double centralFinal;
  final String estimatedSide;

  @override
  List<Object?> get props => <Object?>[
        geometricScore,
        modelDroop,
        droopFinal,
        modelCentral,
        centralFinal,
        estimatedSide,
      ];
}

class HybridFaceResult extends Equatable {
  const HybridFaceResult({
    required this.scoreGeometrico,
    required this.modeloCaida,
    required this.caidaFinal,
    required this.modeloCentral,
    required this.centralFinal,
    required this.ladoEstimado,
    required this.resultadoTexto,
    required this.mensajeResultado,
  });

  final double scoreGeometrico;
  final double modeloCaida;
  final double caidaFinal;
  final double modeloCentral;
  final double centralFinal;
  final String ladoEstimado;
  final String resultadoTexto;
  final String mensajeResultado;

  bool get isPositive => caidaFinal >= 0.45;

  @override
  List<Object?> get props => <Object?>[
        scoreGeometrico,
        modeloCaida,
        caidaFinal,
        modeloCentral,
        centralFinal,
        ladoEstimado,
        resultadoTexto,
        mensajeResultado,
      ];
}

class FaceAssessment extends Equatable {
  const FaceAssessment({
    required this.predictedLabel,
    required this.confidence,
    required this.score,
    required this.controlledFailure,
    this.hybridResult,
  });

  final String predictedLabel;
  final double confidence;
  final double score;
  final bool controlledFailure;
  final HybridFaceResult? hybridResult;

  @override
  List<Object?> get props => <Object?>[
        predictedLabel,
        confidence,
        score,
        controlledFailure,
        hybridResult,
      ];
}
