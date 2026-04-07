import 'dart:async';

import 'package:camera/camera.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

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
    required DisposeFaceCameraUseCase disposeFaceCameraUseCase,
    required FaceCameraDataSource cameraDataSource,
  })  : _startFaceCameraUseCase = startFaceCameraUseCase,
        _detectFaceInPreviewUseCase = detectFaceInPreviewUseCase,
        _captureFaceSeriesUseCase = captureFaceSeriesUseCase,
        _watchFaceCaptureProgressUseCase = watchFaceCaptureProgressUseCase,
        _disposeFaceCameraUseCase = disposeFaceCameraUseCase,
        _cameraDataSource = cameraDataSource,
        super(const FaceInitial()) {
    on<InitializeFaceTest>(_onInitialize);
    on<FaceDetectedInPreviewChanged>(_onPreviewDetectionChanged);
    on<AutoFaceAnalysisTickRequested>(_onAutoFaceAnalysisTickRequested);
    on<FaceCaptureProgressChanged>(_onCaptureProgressChanged);
    on<ResetFaceTest>(_onResetFaceTest);
  }

  final StartFaceCameraUseCase _startFaceCameraUseCase;
  final DetectFaceInPreviewUseCase _detectFaceInPreviewUseCase;
  final CaptureFaceSeriesUseCase _captureFaceSeriesUseCase;
  final WatchFaceCaptureProgressUseCase _watchFaceCaptureProgressUseCase;
  final DisposeFaceCameraUseCase _disposeFaceCameraUseCase;
  final FaceCameraDataSource _cameraDataSource;

  StreamSubscription<FaceDetectionStatus>? _previewSub;
  StreamSubscription<FaceCaptureProgress>? _captureProgressSub;
  Timer? _autoAnalysisTimer;
  bool _captureInProgress = false;

  static const Duration _analysisInterval = Duration(milliseconds: 1300);

  Future<void> _onInitialize(InitializeFaceTest event, Emitter<FaceTestState> emit) async {
    debugPrint('[FACE_UI] initialize_face_test');
    emit(const FaceLoading());
    final AppResult<void> init = await _startFaceCameraUseCase();
    await init.when(
      success: (_) async {
        debugPrint('[FACE_UI] camera_initialized_and_listeners_started');
        _previewSub?.cancel();
        _previewSub = _detectFaceInPreviewUseCase().listen(
          (FaceDetectionStatus detection) => add(FaceDetectedInPreviewChanged(detection)),
        );
        _captureProgressSub?.cancel();
        _captureProgressSub = _watchFaceCaptureProgressUseCase().listen(
          (FaceCaptureProgress progress) => add(FaceCaptureProgressChanged(progress)),
        );
        emit(
          FaceCameraReady(
            cameraController: _cameraDataSource.cameraListenable.value,
            detectionStatus: const FaceDetectionStatus(faceDetected: false, withinGuide: false),
            completedSeries: state.completedSeries,
            finalResult: state.finalResult,
            latestSeries: state.latestSeries,
            captureProgress: state.captureProgress,
            analysisStatus: FaceLiveAnalysisStatus.searchingFace,
          ),
        );
      },
      failure: (error) async {
        debugPrint('[FACE_ERROR][FACE_UI] initialize_failed code=${error.code} message=${error.message}');
        emit(FaceError(error.message));
      },
    );
  }

  void _onPreviewDetectionChanged(FaceDetectedInPreviewChanged event, Emitter<FaceTestState> emit) {
    debugPrint('[FACE_RT] frame_received');
    final FaceDetectionStatus status = event.status;
    final bool ready = _isFaceReady(status);
    debugPrint('[FACE_RT] face_ready_status ready=$ready detected=${status.faceDetected} within_guide=${status.withinGuide} stable=${status.isStable}');

    _syncRealtimeTimer(ready);

    emit(
      FaceCameraReady(
        cameraController: _cameraDataSource.cameraListenable.value,
        detectionStatus: status,
        completedSeries: state.completedSeries,
        finalResult: state.finalResult,
        latestSeries: state.latestSeries,
        captureProgress: state.captureProgress,
        analysisStatus: _statusFromDetection(status),
        latestScore: state.latestScore,
        latestInterpretation: state.latestInterpretation,
        errorMessage: state.errorMessage,
      ),
    );
  }

  Future<void> _onAutoFaceAnalysisTickRequested(
    AutoFaceAnalysisTickRequested event,
    Emitter<FaceTestState> emit,
  ) async {
    if (!_isFaceReady(state.detectionStatus)) {
      debugPrint('[FACE_RT] inference_skipped reason=face_not_ready');
      return;
    }

    if (_captureInProgress) {
      debugPrint('[FACE_RT] inference_ignored_by_lock');
      return;
    }

    _captureInProgress = true;
    emit(
      FaceCameraReady(
        cameraController: _cameraDataSource.cameraListenable.value,
        detectionStatus: state.detectionStatus,
        completedSeries: state.completedSeries,
        finalResult: state.finalResult,
        latestSeries: state.latestSeries,
        captureProgress: state.captureProgress,
        analysisStatus: FaceLiveAnalysisStatus.analyzing,
        latestScore: state.latestScore,
        latestInterpretation: state.latestInterpretation,
      ),
    );

    try {
      debugPrint('[FACE_RT] inference_started');
      final AppResult<FaceSeriesAnalysis> result = await _captureFaceSeriesUseCase(
        const FaceCaptureRequest(
          gestureType: FaceGestureType.neutral,
          imageCount: 1,
          maxAttempts: 1,
          minValidFrames: 1,
          captureIntervalMs: 120,
        ),
      );

      await result.when(
        success: (FaceSeriesAnalysis series) async {
          final FacePredictionLabel interpretation = series.finalSeriesLabel;
          final double score = series.averageDroopScore;
          debugPrint('[FACE_RT] inference_finished');
          debugPrint('[FACE_RT] score_emitted score=${score.toStringAsFixed(4)} label=${interpretation.name}');
          emit(
            FaceSeriesCompleted(
              completedSeries: state.completedSeries,
              latestSeries: series,
              finalResult: state.finalResult,
              cameraController: _cameraDataSource.cameraListenable.value,
              detectionStatus: state.detectionStatus,
              captureProgress: state.captureProgress,
              analysisStatus: FaceLiveAnalysisStatus.scoreAvailable,
              latestScore: score,
              latestInterpretation: interpretation,
            ),
          );
        },
        failure: (error) async {
          debugPrint('[FACE_RT] inference_finished');
          debugPrint('[FACE_RT] error_emitted code=${error.code} message=${error.message}');
          emit(
            FaceCameraReady(
              cameraController: _cameraDataSource.cameraListenable.value,
              detectionStatus: state.detectionStatus,
              completedSeries: state.completedSeries,
              finalResult: state.finalResult,
              latestSeries: state.latestSeries,
              captureProgress: state.captureProgress,
              analysisStatus: FaceLiveAnalysisStatus.analysisError,
              latestScore: state.latestScore,
              latestInterpretation: state.latestInterpretation,
              errorMessage: error.message,
            ),
          );
        },
      );
    } finally {
      _captureInProgress = false;
    }
  }

  void _onCaptureProgressChanged(FaceCaptureProgressChanged event, Emitter<FaceTestState> emit) {
    emit(
      FaceCameraReady(
        cameraController: _cameraDataSource.cameraListenable.value,
        detectionStatus: state.detectionStatus,
        completedSeries: state.completedSeries,
        finalResult: state.finalResult,
        latestSeries: state.latestSeries,
        captureProgress: event.progress,
        analysisStatus: state.analysisStatus,
        latestScore: state.latestScore,
        latestInterpretation: state.latestInterpretation,
        errorMessage: state.errorMessage,
      ),
    );
  }

  void _onResetFaceTest(ResetFaceTest event, Emitter<FaceTestState> emit) {
    _autoAnalysisTimer?.cancel();
    emit(const FaceInitial());
  }

  bool _isFaceReady(FaceDetectionStatus status) => status.faceDetected && status.withinGuide && status.isStable;

  FaceLiveAnalysisStatus _statusFromDetection(FaceDetectionStatus status) {
    if (!status.faceDetected) {
      return FaceLiveAnalysisStatus.searchingFace;
    }
    if (!status.withinGuide) {
      return FaceLiveAnalysisStatus.faceOutOfGuide;
    }
    if (!status.isStable) {
      return FaceLiveAnalysisStatus.faceUnstable;
    }
    return FaceLiveAnalysisStatus.readyToAnalyze;
  }

  void _syncRealtimeTimer(bool ready) {
    if (ready) {
      if (_autoAnalysisTimer != null && _autoAnalysisTimer!.isActive) {
        return;
      }
      debugPrint('[FACE_RT] realtime_timer_started interval_ms=${_analysisInterval.inMilliseconds}');
      _autoAnalysisTimer = Timer.periodic(_analysisInterval, (_) {
        add(const AutoFaceAnalysisTickRequested());
      });
      add(const AutoFaceAnalysisTickRequested());
      return;
    }

    if (_autoAnalysisTimer != null) {
      debugPrint('[FACE_RT] realtime_timer_stopped reason=face_not_ready');
      _autoAnalysisTimer?.cancel();
      _autoAnalysisTimer = null;
    }
  }

  @override
  Future<void> close() async {
    debugPrint('[FACE_UI] disposing_face_bloc');
    _autoAnalysisTimer?.cancel();
    await _previewSub?.cancel();
    await _captureProgressSub?.cancel();
    await _disposeFaceCameraUseCase();
    return super.close();
  }
}
