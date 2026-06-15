import 'dart:async';

import 'package:camera/camera.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/datasources/hybrid_face_service.dart';
import '../../domain/entities/face_assessment.dart';

part 'face_test_event.dart';
part 'face_test_state.dart';

class FaceTestBloc extends Bloc<FaceTestEvent, FaceTestState> {
  FaceTestBloc(this._service) : super(const FaceInitial()) {
    on<InitializeFaceTest>(_initialize);
    on<HybridFaceStateChanged>(_liveStateChanged);
    on<ToggleCameraRequested>(_toggleCamera);
    on<RetryFaceMeasurement>(_retry);
    on<ResetFaceTest>(_reset);
  }

  final HybridFaceService _service;
  StreamSubscription<HybridFaceLiveState>? _subscription;

  Future<void> _initialize(
    InitializeFaceTest _,
    Emitter<FaceTestState> emit,
  ) async {
    emit(const FaceLoading());
    try {
      _subscription ??= _service.states.listen(
        (HybridFaceLiveState value) => add(HybridFaceStateChanged(value)),
      );
      await _service.initialize();
      final bool canFlip = await _service.canSwitchCamera();
      emit(_ready(canFlipCamera: canFlip));
    } catch (error, stack) {
      debugPrint('[FACE_HYBRID] initialization_failed=$error\n$stack');
      emit(const FaceError('No fue posible iniciar la cámara o los modelos faciales.'));
    }
  }

  void _liveStateChanged(
    HybridFaceStateChanged event,
    Emitter<FaceTestState> emit,
  ) {
    if (event.liveState.error != null) {
      debugPrint('[FACE_HYBRID] live_error=${event.liveState.error}');
    }
    emit(_ready(live: event.liveState));
  }

  Future<void> _toggleCamera(
    ToggleCameraRequested _,
    Emitter<FaceTestState> emit,
  ) async {
    try {
      await _service.switchCamera();
    } catch (error) {
      debugPrint('[FACE_HYBRID] switch_camera_failed=$error');
      emit(const FaceError('No fue posible cambiar de cámara.'));
    }
  }

  void _retry(
    RetryFaceMeasurement event,
    Emitter<FaceTestState> emit,
  ) {
    _service.retry();
  }

  Future<void> _reset(
    ResetFaceTest _,
    Emitter<FaceTestState> emit,
  ) async {
    await resetForExit();
    emit(const FaceInitial());
  }

  FaceCameraReady _ready({HybridFaceLiveState? live, bool? canFlipCamera}) {
    return FaceCameraReady(
      cameraController: _service.cameraListenable.value,
      faceDetected: live?.faceDetected ?? state.faceDetected,
      isValid: live?.isValid ?? state.isValid,
      hint: live?.hint ?? state.hint,
      validFrames: live?.validFrames ?? state.validFrames,
      targetFrames: live?.targetFrames ?? state.targetFrames,
      result: live == null ? state.result : live.result,
      canFlipCamera: canFlipCamera ?? state.canFlipCamera,
      activeLensDirection: _service.activeLensDirection,
    );
  }

  Future<void> resetForExit() async {
    await _subscription?.cancel();
    _subscription = null;
    await _service.dispose();
  }

  @override
  Future<void> close() async {
    await resetForExit();
    return super.close();
  }
}
