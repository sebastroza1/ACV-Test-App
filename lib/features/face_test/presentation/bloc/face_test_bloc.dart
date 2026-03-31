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
    on<FaceCaptureProgressChanged>(_onCaptureProgressChanged);
    on<ResetFaceTest>((event, emit) => emit(const FaceInitial()));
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

  Future<void> _onInitialize(InitializeFaceTest event, Emitter<FaceTestState> emit) async {
    emit(const FaceLoading());
    final AppResult<void> init = await _startFaceCameraUseCase();
    await init.when(
      success: (_) async {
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
            validImagesCount: state.validImagesCount,
            failedImagesCount: state.failedImagesCount,
            lastError: state.lastError,
            lastTechnicalMessage: state.lastTechnicalMessage,
            seriesDiagnostics: state.seriesDiagnostics,
          ),
        );
      },
      failure: (error) async => emit(FaceError(error.message)),
    );
  }

  void _onPreviewDetectionChanged(FaceDetectedInPreviewChanged event, Emitter<FaceTestState> emit) {
    final FaceDetectionStatus status = event.status;
    emit(
      FaceCameraReady(
        cameraController: _cameraDataSource.cameraListenable.value,
        detectionStatus: status,
        completedSeries: state.completedSeries,
        finalResult: state.finalResult,
        latestSeries: state.latestSeries,
        captureProgress: state.captureProgress,
        validImagesCount: state.validImagesCount,
        failedImagesCount: state.failedImagesCount,
        lastError: state.lastError,
        lastTechnicalMessage: state.lastTechnicalMessage,
        seriesDiagnostics: state.seriesDiagnostics,
      ),
    );
  }

  void _onCaptureProgressChanged(FaceCaptureProgressChanged event, Emitter<FaceTestState> emit) {
    if (state is! FaceCapturingSeries) {
      return;
    }
    final FaceCapturingSeries current = state as FaceCapturingSeries;
    final Map<FaceGestureType, List<FaceCaptureDiagnostic>> diagnostics =
        Map<FaceGestureType, List<FaceCaptureDiagnostic>>.from(current.seriesDiagnostics);
    if (event.progress.gestureType != null && event.progress.latestDiagnostic != null) {
      final List<FaceCaptureDiagnostic> list =
          List<FaceCaptureDiagnostic>.from(diagnostics[event.progress.gestureType!] ?? const <FaceCaptureDiagnostic>[]);
      list.add(event.progress.latestDiagnostic!);
      diagnostics[event.progress.gestureType!] = list;
    }

    if (event.progress.lastError != null) {
      debugPrint('[face_ui_error] ${event.progress.lastError}');
    }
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
        validImagesCount: event.progress.validCount,
        failedImagesCount: event.progress.failedCount,
        lastError: event.progress.lastError,
        lastTechnicalMessage: event.progress.lastTechnicalMessage ?? event.progress.message,
        seriesDiagnostics: diagnostics,
      ),
    );
  }

  Future<void> _captureSeries(Emitter<FaceTestState> emit, FaceGestureType type) async {
    final FaceDetectionStatus status = state.detectionStatus;
    if (!status.faceDetected || !status.withinGuide) {
      emit(FaceWaitingForFace(
        cameraController: _cameraDataSource.cameraListenable.value,
        detectionStatus: state.detectionStatus,
        completedSeries: state.completedSeries,
        finalResult: state.finalResult,
        latestSeries: state.latestSeries,
        captureProgress: state.captureProgress,
        validImagesCount: state.validImagesCount,
        failedImagesCount: state.failedImagesCount,
        lastError: 'No se detectó un rostro válido en la guía',
        lastTechnicalMessage: 'preview_not_within_guide',
        seriesDiagnostics: state.seriesDiagnostics,
      ));
      return;
    }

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
        captureProgress: const FaceCaptureProgress(captured: 0, analyzed: 0, target: 10, message: 'iniciando'),
        validImagesCount: state.validImagesCount,
        failedImagesCount: state.failedImagesCount,
        lastError: null,
        lastTechnicalMessage: 'capture_started',
        seriesDiagnostics: state.seriesDiagnostics,
      ),
    );

    final FaceCaptureRequest activeRequest = FaceCaptureRequest(
      gestureType: type,
      imageCount: 10,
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

        emit(
          FaceSeriesCompleted(
            completedSeries: updated,
            latestSeries: series,
            finalResult: finalResult ?? state.finalResult,
            cameraController: _cameraDataSource.cameraListenable.value,
            detectionStatus: state.detectionStatus,
            captureProgress: state.captureProgress,
            validImagesCount: state.validImagesCount,
            failedImagesCount: state.failedImagesCount,
            lastError: state.lastError,
            lastTechnicalMessage: 'series_summary_built',
            seriesDiagnostics: state.seriesDiagnostics,
          ),
        );
      },
      failure: (error) async => emit(FaceError(error.message)),
    );
  }

  @override
  Future<void> close() async {
    await _previewSub?.cancel();
    await _captureProgressSub?.cancel();
    await _disposeFaceCameraUseCase();
    return super.close();
  }
}
