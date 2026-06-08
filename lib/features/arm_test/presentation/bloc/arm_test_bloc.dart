import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../data/datasources/arm_sensor_service.dart';
import '../../data/models/arm_imu_sample.dart';
import '../../data/processors/arm_imu_processor.dart';
import '../../domain/entities/arm_assessment.dart';
import '../../domain/services/arm_score_calculator.dart';

part 'arm_test_event.dart';
part 'arm_test_state.dart';

class ArmTestBloc extends Bloc<ArmTestEvent, ArmTestState> {
  ArmTestBloc(this._sensor, this._processor, this._tts) : super(const ArmTestState()) {
    on<ArmModuleStarted>(_onStarted);
    on<ArmFirstSideSelected>(_onSideSelected);
    on<ArmStartSidePressed>(_onStartSide);
    on<ArmNoMobilityPressed>(_onNoMobility);
    on<ArmSkipSidePressed>(_onSkipSide);
    on<ArmSkipModulePressed>(_onSkipModule);
    on<ArmSkipExercisePressed>(_onSkipExercise);
    on<ArmContinuePressed>(_onContinue);
  }

  final ArmSensorService _sensor;
  final ArmImuProcessor _processor;
  final FlutterTts _tts;
  bool _skipCurrentExercise = false;
  Completer<void>? _speakCompleter;
  bool _introSpeechPlayed = false;
  int _flowToken = 0;
  final ArmScoreCalculator _scoreCalculator = const ArmScoreCalculator();
  bool _isEnglish = false;

  void _log(String e) => debugPrint(e);

  Future<void> _onStarted(ArmModuleStarted event, Emitter<ArmTestState> emit) async {
    if (_introSpeechPlayed) {
      return;
    }
    _introSpeechPlayed = true;
    _isEnglish = event.localeTag.toLowerCase().startsWith('en');
    _log('arm_module_started');
    await _tts.setLanguage(_isEnglish ? 'en-US' : 'es-CL');
    await _tts.setSpeechRate(0.55);
    await _tts.awaitSpeakCompletion(true);
    await _speak(_voice('Ahora evaluaremos la movilidad de tus brazos.', 'Now we will assess the movement of your arms.'));
    await _speak(_voice('Elige qué brazo quieres evaluar primero.', 'Choose which arm you want to assess first.'));
    await WakelockPlus.enable();
  }

  Future<void> _onSideSelected(ArmFirstSideSelected event, Emitter<ArmTestState> emit) async {
    _log('arm_selected_first_side');
    final int token = _newFlowToken();
    await _stopVoice();
    emit(state.copyWith(selectedFirstSide: event.side, currentSide: event.side, phase: ArmUiPhase.sideIntro));
    await _runSideFlow(event.side, emit, token);
  }

  Future<void> _onStartSide(ArmStartSidePressed event, Emitter<ArmTestState> emit) async {}

  Future<ArmSideSession?> _runSideExercises(ArmSideSession session, Emitter<ArmTestState> emit, int token) async {
    ArmExerciseResult? drift = await _runExercise(session.side, ArmExerciseType.armDrift, 10, emit, token);
    if (!_isCurrentFlow(token) || drift == null) return null;
    ArmExerciseResult? pron = await _runExercise(session.side, ArmExerciseType.pronatorDrift, 10, emit, token);
    if (!_isCurrentFlow(token) || pron == null) return null;
    ArmExerciseResult? optional;
    final bool showOptional = drift.skipped ^ pron.skipped;
    _log(showOptional ? 'arm_optional_shown' : 'arm_optional_not_shown');
    if (showOptional) {
      optional = await _runExercise(session.side, ArmExerciseType.optionalPronationSupination, 8, emit, token);
      if (!_isCurrentFlow(token)) return null;
    }
    _log('arm_side_completed');
    return session.copyWith(armDrift: drift, pronator: pron, optional: optional);
  }

  Future<ArmExerciseResult?> _runExercise(ArmSide side, ArmExerciseType type, int durationSec, Emitter<ArmTestState> emit, int token) async {
    _skipCurrentExercise = false;
    _log('arm_exercise_started');
    await _speakInstruction(type, token);
    if (!_isCurrentFlow(token)) return null;
    emit(state.copyWith(phase: ArmUiPhase.sideIntro, currentExercise: type, secondsRemaining: 0, progress: 0));
    await _speak(_voice('Ahora voy a calibrar. Quédate quieto.', 'Calibration is starting. Keep still.'), token);
    if (!_isCurrentFlow(token)) return null;
    emit(state.copyWith(phase: ArmUiPhase.calibrating, currentExercise: type, secondsRemaining: 2, progress: 0));
    _log('arm_calibration_started');
    final List<ArmImuSample> calibrationSamples = await _collectSamples(2, emit, token: token);
    if (calibrationSamples.length < 20) {
      _log('arm_calibration_failed');
      return ArmExerciseResult.skipped(type);
    }
    final ArmCalibration calibration = _processor.calibrate(calibrationSamples);
    _log('arm_calibration_completed');
    emit(state.copyWith(phase: ArmUiPhase.measuring, secondsRemaining: durationSec, progress: 0));
    await _speakNonBlocking(_voice('Calibración lista. Ahora se está midiendo.', 'Calibration complete. Measurement is now in progress.'), token);
    final List<ArmImuSample> samples = await _collectSamples(durationSec, emit, measuring: true, token: token);
    if (_skipCurrentExercise) {
      _log('arm_exercise_skipped');
      return ArmExerciseResult.skipped(type);
    }
    final ArmImuMetrics m = _processor.compute(samples, calibration, useRollPrimary: type != ArmExerciseType.armDrift);
    _log('arm_sensor_sampling_rate ${m.samplingRate}');
    final bool invalid = m.sampleCount < 30 || !m.mean.isFinite || !m.maxAbs.isFinite;
    final ArmExerciseResult res = ArmExerciseResult(
      exerciseType: type,
      completed: !invalid,
      skipped: false,
      invalid: invalid,
      invalidReason: invalid ? 'invalid_or_low_samples' : '',
      noMobilityReported: false,
      durationSeconds: durationSec,
      sampleCount: m.sampleCount,
      samplingRateEstimate: m.samplingRate,
      driftAngleMean: type == ArmExerciseType.armDrift ? m.mean : 0,
      driftAngleMax: type == ArmExerciseType.armDrift ? m.maxAbs : 0,
      pronationAngleMean: type != ArmExerciseType.armDrift ? m.mean : 0,
      pronationAngleMax: type != ArmExerciseType.armDrift ? m.maxAbs : 0,
      angleStdDev: m.stdDev,
      percentTimeAbove3Deg: m.percentAbove3,
      percentTimeAbove5Deg: m.percentAbove5,
      timeToStable: 0,
      angularVelocityMean: 0,
      angularVelocityStd: 0,
      movementCycles: 0,
      rangeOfMotion: 0,
      movementRegularity: 0,
    );
    _log('arm_exercise_completed');
    if (type == ArmExerciseType.armDrift) {
      await _speak(_voice('Listo. Puedes bajar el brazo.', 'Done. You can lower your arm.'), token);
    } else {
      await _speak(_voice('Listo. Puedes descansar.', 'Done. You can rest.'), token);
    }
    return res;
  }

  Future<List<ArmImuSample>> _collectSamples(int seconds, Emitter<ArmTestState> emit, {bool measuring = false, int? token}) async {
    final List<ArmImuSample> samples = <ArmImuSample>[];
    StreamSubscription<ArmImuSample>? sub;
    try {
      sub = _sensor.streamSamples().listen(samples.add);
    } catch (_) {
      return <ArmImuSample>[];
    }
    final Stopwatch sw = Stopwatch()..start();
    while (sw.elapsed.inSeconds < seconds) {
      await Future<void>.delayed(const Duration(seconds: 1));
      if (_skipCurrentExercise || (token != null && !_isCurrentFlow(token))) break;
      final int rem = seconds - sw.elapsed.inSeconds;
      emit(state.copyWith(phase: measuring ? ArmUiPhase.measuring : ArmUiPhase.calibrating, secondsRemaining: rem.clamp(0, seconds), progress: (sw.elapsed.inMilliseconds / (seconds * 1000)).clamp(0, 1)));
      if (measuring && rem == 5) await _speak(_voice('Quedan cinco segundos.', 'Five seconds remaining.'), token);
      if (measuring && rem == 3) await _speak(_voice('Quedan tres segundos.', 'Three seconds remaining.'), token);
    }
    await sub.cancel();
    return samples;
  }

  Future<void> _onNoMobility(ArmNoMobilityPressed event, Emitter<ArmTestState> emit) async {
    _newFlowToken();
    _log('arm_no_mobility_reported');
    final ArmSide? side = state.currentSide;
    if (side == null) return;

    final ArmSideSession session = ArmSideSession(side: side, noMobilityReported: true);

    final ArmAssessment finalAssessment = ArmAssessment(
      symmetry: 0,
      startDelayMs: 0,
      stability: 0,
      score: 100,
      moduleSkipped: false,
      left: side == ArmSide.left ? _toSummary(session) : _toSummary(state.left),
      right: side == ArmSide.right ? _toSummary(session) : _toSummary(state.right),
      recommendationMessage:
          'Se reportó ausencia de movilidad en un brazo. Este resultado indica una alteración motora marcada en el módulo Arm. No constituye un diagnóstico médico. Si el síntoma apareció de forma repentina o se acompaña de caída facial o dificultad para hablar, busca atención médica inmediata.',
    );

    emit(state.copyWith(
      left: side == ArmSide.left ? session : state.left,
      right: side == ArmSide.right ? session : state.right,
      phase: ArmUiPhase.moduleResult,
      finalAssessment: finalAssessment,
    ));
    await _stopVoice();
    await _speak(_voice('Se reportó ausencia de movilidad en un brazo. Finalizamos el módulo de brazo.', 'Inability to move one arm was reported. The arm module is now complete.'), _flowToken);
    WakelockPlus.disable();
  }

  Future<void> _onSkipSide(ArmSkipSidePressed event, Emitter<ArmTestState> emit) async {
    _newFlowToken();
    await _stopVoice();
    _log('arm_side_skipped');
    final ArmSide side = state.currentSide!;
    _saveSideAndAdvance(ArmSideSession(side: side, sideSkipped: true), emit);
  }

  Future<void> _onSkipModule(ArmSkipModulePressed event, Emitter<ArmTestState> emit) async {
    _newFlowToken();
    await _stopVoice();
    emit(state.copyWith(moduleSkipped: true, phase: ArmUiPhase.moduleResult, finalAssessment: const ArmAssessment(symmetry: 0, startDelayMs: 0, stability: 0, score: 0, moduleSkipped: true)));
    WakelockPlus.disable();
  }

  Future<void> _onSkipExercise(ArmSkipExercisePressed event, Emitter<ArmTestState> emit) async {
    _skipCurrentExercise = true;
    await _stopVoice();
  }

  Future<void> _onContinue(ArmContinuePressed event, Emitter<ArmTestState> emit) async {
    // Flujo automático: continuar manual no requerido.

    if (state.phase == ArmUiPhase.sideResult) {
      final ArmSide next = state.currentSide == ArmSide.left ? ArmSide.right : ArmSide.left;
      final bool doneNext = (next == ArmSide.left ? state.left : state.right) != null;
      if (!doneNext) {
        emit(state.copyWith(currentSide: next, phase: ArmUiPhase.sideIntro));
        return;
        return;
      }
    }
    final ArmAssessment finalAssessment = _buildAssessment();
    _log('arm_module_completed');
    emit(state.copyWith(phase: ArmUiPhase.moduleResult, finalAssessment: finalAssessment));
    WakelockPlus.disable();
  }

  ArmAssessment _buildAssessment() {
    final ArmSideSession? l = state.left;
    final ArmSideSession? r = state.right;

    final bool leftNoMobility = l?.noMobilityReported ?? false;
    final bool rightNoMobility = r?.noMobilityReported ?? false;
    if (leftNoMobility || rightNoMobility) {
      return ArmAssessment(
        symmetry: 0,
        startDelayMs: 0,
        stability: 0,
        score: 100,
        left: _toSummary(l),
        right: _toSummary(r),
        moduleSkipped: false,
        recommendationMessage:
            'Se reportó ausencia de movilidad en un brazo. Este resultado indica una alteración motora marcada en el módulo Arm. No constituye un diagnóstico médico. Si el síntoma apareció de forma repentina o se acompaña de caída facial o dificultad para hablar, busca atención médica inmediata.',
      );
    }

    final bool bothSkipped = (l?.sideSkipped ?? false) && (r?.sideSkipped ?? false);
    if (bothSkipped) {
      return ArmAssessment(
        symmetry: 0,
        startDelayMs: 0,
        stability: 0,
        score: 0,
        left: _toSummary(l),
        right: _toSummary(r),
        moduleSkipped: true,
        recommendationMessage: 'Módulo Arm omitido o no evaluable.',
      );
    }

    final bool hasBoth = l != null && r != null && !(l.sideSkipped || r.sideSkipped);
    if (!hasBoth) {
      return ArmAssessment(
        symmetry: 0,
        startDelayMs: 0,
        stability: ((l?.armDrift?.angleStdDev ?? 0) + (r?.armDrift?.angleStdDev ?? 0)) / 2,
        score: 0,
        left: _toSummary(l),
        right: _toSummary(r),
        moduleSkipped: false,
        recommendationMessage:
            'Evaluación parcial del módulo Arm. Este resultado no constituye un diagnóstico médico. Si los síntomas son repentinos o se acompañan de caída facial o dificultad para hablar, busca atención médica inmediata.',
      );
    }

    final double leftDriftMax = l.armDrift?.driftAngleMax ?? 0;
    final double rightDriftMax = r.armDrift?.driftAngleMax ?? 0;
    final double leftPronationMax = l.pronator?.pronationAngleMax ?? 0;
    final double rightPronationMax = r.pronator?.pronationAngleMax ?? 0;
    final double leftStdDev = ((l.armDrift?.angleStdDev ?? 0) + (l.pronator?.angleStdDev ?? 0)) / 2;
    final double rightStdDev = ((r.armDrift?.angleStdDev ?? 0) + (r.pronator?.angleStdDev ?? 0)) / 2;

    final ArmScoreDebug debug = _scoreCalculator.compute(
      leftDriftMax: leftDriftMax,
      rightDriftMax: rightDriftMax,
      leftPronationMax: leftPronationMax,
      rightPronationMax: rightPronationMax,
      leftStdDev: leftStdDev,
      rightStdDev: rightStdDev,
    );

    _log('arm_score_debug leftDriftMax=$leftDriftMax rightDriftMax=$rightDriftMax leftPronationMax=$leftPronationMax rightPronationMax=$rightPronationMax leftStdDev=$leftStdDev rightStdDev=$rightStdDev driftAsymmetry=${debug.driftAsymmetry} pronationAsymmetry=${debug.pronationAsymmetry} stabilityAsymmetry=${debug.stabilityAsymmetry} absoluteRisk=${debug.absoluteRisk} finalSuspicionScore=${(debug.finalSuspicionRatio * 100).toStringAsFixed(2)}');

    final double asymmetryAvg = (debug.driftAsymmetry + debug.pronationAsymmetry + debug.stabilityAsymmetry) / 3;
    final double symmetryRatio = (1 - asymmetryAvg).clamp(0, 1);

    return ArmAssessment(
      symmetry: symmetryRatio,
      startDelayMs: 0,
      stability: (leftStdDev + rightStdDev) / 2,
      score: (debug.finalSuspicionRatio * 100).clamp(0, 100),
      left: _toSummary(l),
      right: _toSummary(r),
      recommendationMessage:
          'Este resultado no constituye un diagnóstico médico. Si los síntomas son repentinos o se acompañan de caída facial o dificultad para hablar, busca atención médica inmediata.',
    );
  }

  ArmSideSummary? _toSummary(ArmSideSession? s) {
    if (s == null) return null;
    return ArmSideSummary(side: s.side, sideSkipped: s.sideSkipped, noMobilityReported: s.noMobilityReported, driftMax: s.armDrift?.driftAngleMax ?? 0, pronationMax: s.pronator?.pronationAngleMax ?? 0, stdDev: ((s.armDrift?.angleStdDev ?? 0) + (s.pronator?.angleStdDev ?? 0)) / 2);
  }

  ArmSideSession _applySide(ArmTestState st, ArmSideSession side) => side;

  void _saveSideAndAdvance(ArmSideSession session, Emitter<ArmTestState> emit) {
    if (session.side == ArmSide.left) {
      emit(state.copyWith(left: session, phase: ArmUiPhase.sideResult));
    } else {
      emit(state.copyWith(right: session, phase: ArmUiPhase.sideResult));
    }
  }



  int _newFlowToken() => ++_flowToken;
  bool _isCurrentFlow(int token) => token == _flowToken;

  Future<void> _stopVoice() async {
    _speakCompleter?.complete();
    _speakCompleter = null;
    await _tts.stop();
  }

  Future<void> _runSideFlow(ArmSide side, Emitter<ArmTestState> emit, int token) async {
    if (!_isCurrentFlow(token)) return;
    _log('arm_side_started');
    await _speakSide(side, token);
    if (!_isCurrentFlow(token)) return;
    final ArmSideSession? afterMain = await _runSideExercises(ArmSideSession(side: side), emit, token);
    if (!_isCurrentFlow(token) || afterMain == null) return;
    final ArmSideSession updated = _applySide(state, afterMain);
    emit(state.copyWith(left: updated.side == ArmSide.left ? updated : state.left, right: updated.side == ArmSide.right ? updated : state.right, phase: ArmUiPhase.sideResult));

    final ArmSide next = side == ArmSide.left ? ArmSide.right : ArmSide.left;
    final bool doneNext = (next == ArmSide.left ? state.left : state.right) != null;
    if (!doneNext) {
      await _stopVoice();
      if (!_isCurrentFlow(token)) return;
      await _speak(_voice('Terminamos con este brazo.', 'We have finished assessing this arm.'), token);
      await _speak(_voice('Ahora cambia el teléfono a la otra mano.', 'Now move the phone to your other hand.'), token);
      await _speak(_voice('Comenzaremos en unos segundos.', 'We will begin in a few seconds.'), token);
      await Future<void>.delayed(const Duration(seconds: 4));
      if (!_isCurrentFlow(token)) return;
      emit(state.copyWith(currentSide: next, phase: ArmUiPhase.sideIntro));
      await _runSideFlow(next, emit, token);
      return;
    }

    final ArmAssessment finalAssessment = _buildAssessment();
    _log('arm_module_completed');
    emit(state.copyWith(phase: ArmUiPhase.moduleResult, finalAssessment: finalAssessment));
    WakelockPlus.disable();
  }
  Future<void> _speakSide(ArmSide side, int token) async {
    final String sideName = side == ArmSide.right ? _voice('derecho', 'right') : _voice('izquierdo', 'left');
    await _speak(_voice('Evaluaremos el brazo $sideName.', 'We will assess your $sideName arm.'), token);
    await _speak(_voice('Toma el teléfono con esa mano.', 'Hold the phone in that hand.'), token);
    await _speak(_voice('Si no puedes mover este brazo, presiona el botón rojo.', 'If you cannot move this arm, press the red button.'), token);
  }

  Future<void> _speakInstruction(ArmExerciseType type, int token) async {
    if (type == ArmExerciseType.armDrift) {
      await _speak(_voice('Primera prueba: mantener el brazo levantado.', 'First test: keep your arm raised.'), token);

      await _speak(_voice('Estira el brazo hacia adelante, a la altura del hombro.', 'Extend your arm forward at shoulder height.'), token);
      await _speak(_voice('Mantén el codo lo más recto posible.', 'Keep your elbow as straight as possible.'), token);
      await _speak(_voice('No dejes que el brazo baje.', 'Do not let your arm drop.'), token);

    } else if (type == ArmExerciseType.pronatorDrift) {
      await _speak(_voice('Segunda prueba: mantener la palma hacia arriba.', 'Second test: keep your palm facing up.'), token);

      await _speak(_voice('Estira el brazo hacia adelante.', 'Extend your arm forward.'), token);
      await _speak(_voice('Gira la mano para que la palma mire hacia arriba.', 'Turn your hand so your palm faces up.'), token);
      await _speak(_voice('No gires la muñeca a propósito.', 'Do not intentionally turn your wrist.'), token);
      await _speak(_voice('Evita que la mano rote hacia abajo.', 'Keep your hand from rotating downward.'), token);
    } else {
      await _speak(_voice('Prueba complementaria.', 'Additional test.'), token);

      await _speak(_voice('Gira lentamente la mano: palma arriba, palma abajo y vuelve arriba.', 'Slowly rotate your hand: palm up, palm down, and back up.'), token);
      await _speak(_voice('No sacudas el brazo.', 'Do not shake your arm.'), token);
    }
  }

  String _voice(String spanish, String english) => _isEnglish ? english : spanish;

  Future<void> _speakNonBlocking(String text, int token) async {
    if (!_isCurrentFlow(token)) return;
    final String clean = text.trim();
    if (clean.isEmpty) return;
    await _tts.speak(clean);
  }

  Future<void> _speak(String text, [int? token]) async {
    if (token != null && !_isCurrentFlow(token)) return;
    final String clean = text.trim();
    if (clean.isEmpty) {
      return;
    }

    final Completer<void> completer = Completer<void>();
    _speakCompleter = completer;

    _tts.setCompletionHandler(() {
      if (!completer.isCompleted) {
        completer.complete();
      }
    });
    _tts.setErrorHandler((dynamic message) {
      if (!completer.isCompleted) {
        completer.complete();
      }
    });
    _tts.setCancelHandler(() {
      if (!completer.isCompleted) {
        completer.complete();
      }
    });

    await _stopVoice();
    if (token != null && !_isCurrentFlow(token)) return;
    await _tts.speak(clean);

    await completer.future.timeout(
      const Duration(seconds: 12),
      onTimeout: () {
        if (!completer.isCompleted) {
          completer.complete();
        }
      },
    );

    if (identical(_speakCompleter, completer)) {
      _speakCompleter = null;
    }
  }

  Future<void> cleanupForExit() async {
    _newFlowToken();
    _skipCurrentExercise = true;
    await _stopVoice();
    await _tts.stop();
    await WakelockPlus.disable();
  }

  @override
  Future<void> close() async {
    _log('module_dispose_called module=arm');
    await cleanupForExit();
    return super.close();
  }
}
