import 'dart:async';

import 'package:camera/camera.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/app_error.dart';
import '../../../../core/errors/app_result.dart';
import '../../data/datasources/face_capture_data_source.dart';
import '../../domain/entities/face_assessment.dart';
import '../../domain/usecases/face_test_usecases.dart';

part 'face_test_event.dart';
part 'face_test_state.dart';

class FaceTestBloc extends Bloc<FaceTestEvent, FaceTestState> {
  FaceTestBloc({
    required StartFaceCameraUseCase startFaceCameraUseCase,
    required DetectFaceInPreviewUseCase detectFaceInPreviewUseCase,
    required CaptureFaceSeriesUseCase captureFaceSeriesUseCase,
    required WatchFaceCaptureProgressUseCase watchFaceCaptureProgressUseCase,
    required BuildFinalFaceResultUseCase buildFinalFaceResultUseCase,
    required DisposeFaceCameraUseCase disposeFaceCameraUseCase,
    required FaceCameraDataSource cameraDataSource,
  })  : _startFaceCameraUseCase = startFaceCameraUseCase,
        _detectFaceInPreviewUseCase = detectFaceInPreviewUseCase,
        _captureFaceSeriesUseCase = captureFaceSeriesUseCase,
        _watchFaceCaptureProgressUseCase = watchFaceCaptureProgressUseCase,
        _buildFinalFaceResultUseCase = buildFinalFaceResultUseCase,
        _disposeFaceCameraUseCase = disposeFaceCameraUseCase,
        _cameraDataSource = cameraDataSource,
        super(const FaceInitial()) {
    on<InitializeFaceTest>(_onInitialize);
    on<FaceDetectedInPreviewChanged>(_onPreviewDetectionChanged);
    on<CaptureNeutralSeriesRequested>((event, emit) => _captureSeries(emit, FaceGestureType.neutral));
    on<CaptureSmileSeriesRequested>((event, emit) => _captureSeries(emit, FaceGestureType.smile));
    on<CaptureAngrySeriesRequested>((event, emit) => _captureSeries(emit, FaceGestureType.angry));
    on<CaptureCurrentStepRequested>(_onCaptureCurrentStepRequested);
    on<ToggleCameraRequested>(_onToggleCameraRequested);
    on<FaceCaptureProgressChanged>(_onCaptureProgressChanged);
    on<ResetFaceTest>(_onResetFaceTest);
  }

  final StartFaceCameraUseCase _startFaceCameraUseCase;
  final DetectFaceInPreviewUseCase _detectFaceInPreviewUseCase;
  final CaptureFaceSeriesUseCase _captureFaceSeriesUseCase;
  final WatchFaceCaptureProgressUseCase _watchFaceCaptureProgressUseCase;
  final BuildFinalFaceResultUseCase _buildFinalFaceResultUseCase;
  final DisposeFaceCameraUseCase _disposeFaceCameraUseCase;
  final FaceCameraDataSource _cameraDataSource;

  StreamSubscription<FaceDetectionStatus>? _previewSub;
  StreamSubscription<FaceCaptureProgress>? _captureProgressSub;
  bool _captureInProgress = false;
  FaceGestureType? _activeCaptureGesture;
  static const String _genericCaptureErrorMessage = 'No se pudo analizar esta captura. Intenta nuevamente.';
  static const String _modelStatusLoading = 'face_model_status_loading';
  static const String _modelStatusLoaded = 'face_model_status_loaded';
  static const String _modelStatusError = 'face_model_status_error';
  String _currentModelStatus = _modelStatusLoading;

  Future<void> _onResetFaceTest(ResetFaceTest event, Emitter<FaceTestState> emit) async {
    await resetForExit();
    _currentModelStatus = _modelStatusLoading;
    emit(const FaceInitial());
  }

  Future<void> resetForExit() async {
    await _previewSub?.cancel();
    _previewSub = null;
    debugPrint('stream_cancelled module=face');
    await _captureProgressSub?.cancel();
    _captureProgressSub = null;
    debugPrint('stream_cancelled module=face');
    await _disposeFaceCameraUseCase();
    debugPrint('camera_cancelled module=face');
  }

  Future<void> _onCaptureCurrentStepRequested(
    CaptureCurrentStepRequested event,
    Emitter<FaceTestState> emit,
  ) async {
    final FaceGestureType? gesture = _gestureForStep(state.currentStep);
    if (gesture == null) {
      debugPrint('[FACE_UI] capture_request_ignored reason=flow_done');
      return;
    }
    await _captureSeries(emit, gesture);
  }

  Future<void> _onInitialize(InitializeFaceTest event, Emitter<FaceTestState> emit) async {
    debugPrint('[FACE_UI] initialize_face_test');
    _setModelStatus(_modelStatusLoading);
    emit(const FaceLoading());
    final AppResult<void> init = await _startFaceCameraUseCase();
    await init.when(
      success: (_) async {
        debugPrint('[FACE_UI] camera_initialized_and_listeners_started');
        _setModelStatus(_modelStatusLoaded);
        debugPrint('[FACE_UI] face_init_success');
        debugPrint('[FACE_UI] model_status_ui_value=$_currentModelStatus');
        _previewSub?.cancel();
        _previewSub = _detectFaceInPreviewUseCase().listen(
          (FaceDetectionStatus detection) => add(FaceDetectedInPreviewChanged(detection)),
        );
        _captureProgressSub?.cancel();
        _captureProgressSub = _watchFaceCaptureProgressUseCase().listen(
          (FaceCaptureProgress progress) => add(FaceCaptureProgressChanged(progress)),
        );
        final bool canFlipCamera = await _cameraDataSource.canSwitchCamera();
        emit(
          _buildCameraReadyState(
            detectionStatus: const FaceDetectionStatus(faceDetected: false, withinGuide: false),
            currentStep: FaceStep.neutral,
            canFlipCamera: canFlipCamera,
          ),
        );
      },
      failure: (error) async {
        debugPrint('[FACE_UI] face_init_failure');
        debugPrint('[FACE_ERROR][FACE_UI] initialize_failed code=${error.code} message=${error.message}');
        if (error.code == 'face_tflite_not_loaded' ||
            error.code == 'face_feature_spec_invalid' ||
            error.code == 'face_spec_missing') {
          _setModelStatus(_modelStatusError);
          debugPrint('[FACE_UI] model_status_ui_value=$_currentModelStatus');
          emit(
            _buildCameraReadyState(
              detectionStatus: const FaceDetectionStatus(faceDetected: false, withinGuide: false),
              currentStep: FaceStep.neutral,
              canFlipCamera: state.canFlipCamera,
            ),
          );
        }
        debugPrint('[FACE_UI] ui_error_message=${error.message}');
        emit(FaceError(error.message));
      },
    );
  }

  void _onPreviewDetectionChanged(FaceDetectedInPreviewChanged event, Emitter<FaceTestState> emit) {
    if (event.status.faceDetected && event.status.withinGuide) {
      debugPrint('[FACE_UI] preview_face_centered');
    }
    final FaceDetectionStatus status = event.status;
    emit(
      _buildCameraReadyState(
        detectionStatus: status,
        currentStep: state.currentStep,
        canFlipCamera: state.canFlipCamera,
      ),
    );
  }

  Future<void> _onToggleCameraRequested(ToggleCameraRequested event, Emitter<FaceTestState> emit) async {
    if (_captureInProgress) {
      return;
    }
    try {
      final bool canFlipCamera = await _cameraDataSource.canSwitchCamera();
      if (!canFlipCamera) {
        return;
      }
      await _cameraDataSource.switchCamera();
      emit(
        _buildCameraReadyState(
          detectionStatus: const FaceDetectionStatus(faceDetected: false, withinGuide: false),
          currentStep: state.currentStep,
          canFlipCamera: true,
        ),
      );
    } catch (error) {
      debugPrint('[FACE_ERROR][FACE_UI] camera_switch_failed error=$error');
      emit(const FaceError('No fue posible cambiar de cámara'));
      emit(
        _buildCameraReadyState(
          detectionStatus: state.detectionStatus,
          currentStep: state.currentStep,
          canFlipCamera: state.canFlipCamera,
        ),
      );
    }
  }

  void _onCaptureProgressChanged(FaceCaptureProgressChanged event, Emitter<FaceTestState> emit) {
    if (state is! FaceCapturingSeries) {
      return;
    }
    final FaceCapturingSeries current = state as FaceCapturingSeries;
    emit(
      FaceCapturingSeries(
        gestureType: current.gestureType,
        captureIndex: event.progress.analyzed.clamp(0, current.total),
        total: current.total,
        completedSeries: current.completedSeries,
        cameraController: current.cameraController,
        detectionStatus: current.detectionStatus,
        finalResult: current.finalResult,
        latestSeries: current.latestSeries,
        captureProgress: event.progress,
        modelStatusMessage: _currentModelStatus,
        currentStep: current.currentStep,
        canFlipCamera: current.canFlipCamera,
        activeLensDirection: current.activeLensDirection,
      ),
    );
  }

  Future<void> _captureSeries(Emitter<FaceTestState> emit, FaceGestureType type) async {
    if (_captureInProgress) {
      debugPrint(
        '[FACE_UI] capture_request_ignored reason=capture_in_progress gesture=${type.name} active_gesture=${_activeCaptureGesture?.name}',
      );
      return;
    }

    final FaceDetectionStatus status = state.detectionStatus;
    if (!status.faceDetected || !status.withinGuide || !status.isStable) {
      debugPrint('[FACE_UI] capture_blocked_face_not_centered');
      emit(FaceWaitingForFace(
        cameraController: _cameraDataSource.cameraListenable.value,
        detectionStatus: state.detectionStatus,
        completedSeries: state.completedSeries,
        finalResult: state.finalResult,
        latestSeries: state.latestSeries,
        captureProgress: state.captureProgress,
        modelStatusMessage: _currentModelStatus,
        currentStep: state.currentStep,
        canFlipCamera: state.canFlipCamera,
        activeLensDirection: state.activeLensDirection,
      ));
      return;
    }

    _captureInProgress = true;
    _activeCaptureGesture = type;
    debugPrint('[FACE_UI] capture_buttons_disabled active_gesture=${type.name}');

    try {
      debugPrint('[FACE_UI] start_block_capture gesture=${type.name}');
      emit(
        FaceCapturingSeries(
          gestureType: type,
          captureIndex: 0,
          total: 10,
          completedSeries: state.completedSeries,
          cameraController: _cameraDataSource.cameraListenable.value,
          detectionStatus: state.detectionStatus,
          finalResult: state.finalResult,
          latestSeries: state.latestSeries,
          captureProgress: const FaceCaptureProgress(captured: 0, analyzed: 0, target: 10, message: 'capture_started'),
          modelStatusMessage: _currentModelStatus,
          currentStep: state.currentStep,
          canFlipCamera: state.canFlipCamera,
          activeLensDirection: state.activeLensDirection,
        ),
      );
      debugPrint('[FACE_UI] capture_started step=${state.currentStep.name} gesture=${type.name}');

      final FaceCaptureRequest activeRequest = FaceCaptureRequest(
        gestureType: type,
        imageCount: 10,
        maxAttempts: 18,
        minValidFrames: 8,
      );

      final AppResult<FaceSeriesAnalysis> result = await _captureFaceSeriesUseCase(activeRequest);

      await result.when(
        success: (FaceSeriesAnalysis series) async {
          final Map<FaceGestureType, FaceSeriesAnalysis> updated = Map<FaceGestureType, FaceSeriesAnalysis>.from(
            state.completedSeries,
          )..[type] = series;

          FaceTestResult? finalResult;
          if (updated.length == 3 &&
              updated.containsKey(FaceGestureType.neutral) &&
              updated.containsKey(FaceGestureType.smile) &&
              updated.containsKey(FaceGestureType.angry)) {
            final AppResult<FaceTestResult> finalResultApp = await _buildFinalFaceResultUseCase(
              neutralSeries: updated[FaceGestureType.neutral]!,
              smileSeries: updated[FaceGestureType.smile]!,
              angrySeries: updated[FaceGestureType.angry]!,
            );
            finalResult = finalResultApp.when(
              success: (FaceTestResult data) => data,
              failure: (_) => null,
            );
          }

          final double score = (series.averageDroopScore * 100);
          debugPrint('[FACE_UI] score_obtained step=${state.currentStep.name} gesture=${type.name} score=${score.toStringAsFixed(2)}');
          final double runningAverage = updated.values.fold<double>(
                0,
                (double acc, FaceSeriesAnalysis item) => acc + item.averageDroopScore,
              ) /
              updated.length;
          debugPrint('[FACE_UI] average_updated samples=${updated.length} average=${(runningAverage * 100).toStringAsFixed(2)}');
          final FaceStep previousStep = state.currentStep;
          final FaceStep nextStep = _nextStep(previousStep);
          if (previousStep != nextStep) {
            debugPrint('[FACE_UI] face_step_changed from=${previousStep.name} to=${nextStep.name}');
          }

          emit(
            FaceSeriesCompleted(
              completedSeries: updated,
              latestSeries: series,
              finalResult: finalResult ?? state.finalResult,
              cameraController: _cameraDataSource.cameraListenable.value,
              detectionStatus: state.detectionStatus,
              captureProgress: state.captureProgress,
              modelStatusMessage: _currentModelStatus,
              currentStep: nextStep,
              canFlipCamera: state.canFlipCamera,
              activeLensDirection: state.activeLensDirection,
            ),
          );
          debugPrint('[FACE_UI] capture_completed step=${previousStep.name} gesture=${type.name}');
          debugPrint(
            '[FACE_UI] capture_finished_success gesture=${type.name} valid=${series.validAnalyses}/${series.totalImages}',
          );
        },
        failure: (error) async {
          final String previousModelStatus = _currentModelStatus;
          final _FaceUiErrorDecision decision = _resolveFaceUiError(
            error: error,
          );
          debugPrint(
            '[FACE_PIPELINE_ERROR] code=${error.code} message=${error.message} '
            'gesture=${type.name} block=${type.name} frame_index=${state.captureProgress.analyzed} '
            'ui_visible=${decision.showToUser} ui_message=${decision.userMessage ?? 'none'}',
          );
          if (decision.showToUser && decision.userMessage != null) {
            debugPrint('[FACE_UI] ui_error_message=${decision.userMessage}');
            emit(FaceError(decision.userMessage!));
          } else {
            debugPrint('[FACE_PIPELINE_DEBUG] technical_error_suppressed_from_ui code=${error.code}');
          }
          final String nextModelStatus = error.code == 'face_tflite_not_loaded' ||
                  error.code == 'face_feature_spec_invalid' ||
                  error.code == 'face_spec_missing'
              ? _modelStatusError
              : previousModelStatus;
          _setModelStatus(nextModelStatus);
          debugPrint('[FACE_UI] model_status_ui_value=$_currentModelStatus');
          emit(
            _buildCameraReadyState(
              detectionStatus: state.detectionStatus,
              currentStep: state.currentStep,
              canFlipCamera: state.canFlipCamera,
            ),
          );
          debugPrint('[FACE_CAPTURE_ABORT] capture_error_recovered_to_camera_ready gesture=${type.name}');
        },
      );
    } finally {
      _captureInProgress = false;
      _activeCaptureGesture = null;
      debugPrint('[FACE_UI] capture_buttons_enabled');
      debugPrint('[FACE_UI] capture_lock_released');
    }
  }

  @override
  Future<void> close() async {
    debugPrint('[FACE_UI] disposing_face_bloc');
    await resetForExit();
    return super.close();
  }

  _FaceUiErrorDecision _resolveFaceUiError({
    required AppError error,
  }) {
    final String code = error.code;
    final bool technical = _isTechnicalPipelineError(code);
    if (technical) {
      return const _FaceUiErrorDecision(showToUser: false, userMessage: null);
    }
    final String message = error.message.trim().isEmpty ? _genericCaptureErrorMessage : error.message;
    return _FaceUiErrorDecision(showToUser: true, userMessage: message);
  }

  bool _isTechnicalPipelineError(String code) {
    const Set<String> technicalCodes = <String>{
      'face_invalid_vector',
      'face_invalid_input_dim',
      'face_invalid_normalized_values',
      'face_invalid_output_shape',
      'face_feature_spec_invalid',
      'face_invalid_vector_length',
      'feature_scale_invalid',
      'landmark_count_mismatch',
      'face_mesh_failed',
      'face_inference_failed',
    };
    return technicalCodes.contains(code);
  }

  void _logModelStatusTransition({required String from, required String to}) {
    debugPrint('[FACE_UI] model_status_transition from=$from to=$to');
  }

  void _setModelStatus(String next) {
    if (_currentModelStatus == next) {
      return;
    }
    _logModelStatusTransition(from: _currentModelStatus, to: next);
    _currentModelStatus = next;
  }

  FaceStep _nextStep(FaceStep current) {
    return switch (current) {
      FaceStep.neutral => FaceStep.smile,
      FaceStep.smile => FaceStep.angry,
      FaceStep.angry => FaceStep.done,
      FaceStep.done => FaceStep.done,
    };
  }

  FaceGestureType? _gestureForStep(FaceStep step) {
    return switch (step) {
      FaceStep.neutral => FaceGestureType.neutral,
      FaceStep.smile => FaceGestureType.smile,
      FaceStep.angry => FaceGestureType.angry,
      FaceStep.done => null,
    };
  }

  FaceCameraReady _buildCameraReadyState({
    required FaceDetectionStatus detectionStatus,
    required FaceStep currentStep,
    required bool canFlipCamera,
  }) {
    return FaceCameraReady(
      cameraController: _cameraDataSource.cameraListenable.value,
      detectionStatus: detectionStatus,
      completedSeries: state.completedSeries,
      finalResult: state.finalResult,
      latestSeries: state.latestSeries,
      captureProgress: state.captureProgress,
      modelStatusMessage: _currentModelStatus,
      currentStep: currentStep,
      canFlipCamera: canFlipCamera,
      activeLensDirection: _cameraDataSource.activeLensDirection,
    );
  }
}

class _FaceUiErrorDecision {
  const _FaceUiErrorDecision({required this.showToUser, required this.userMessage});

  final bool showToUser;
  final String? userMessage;
}
