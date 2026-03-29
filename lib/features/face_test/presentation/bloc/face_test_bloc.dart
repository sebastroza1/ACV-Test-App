import 'dart:async';

import 'package:camera/camera.dart';
import 'package:equatable/equatable.dart';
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
    required BuildFinalFaceResultUseCase buildFinalFaceResultUseCase,
    required DisposeFaceCameraUseCase disposeFaceCameraUseCase,
    required FaceCameraDataSource cameraDataSource,
  })  : _startFaceCameraUseCase = startFaceCameraUseCase,
        _detectFaceInPreviewUseCase = detectFaceInPreviewUseCase,
        _captureFaceSeriesUseCase = captureFaceSeriesUseCase,
        _buildFinalFaceResultUseCase = buildFinalFaceResultUseCase,
        _disposeFaceCameraUseCase = disposeFaceCameraUseCase,
        _cameraDataSource = cameraDataSource,
        super(const FaceInitial()) {
    on<InitializeFaceTest>(_onInitialize);
    on<FaceDetectedInPreviewChanged>(_onPreviewDetectionChanged);
    on<CaptureNeutralSeriesRequested>((event, emit) => _captureSeries(emit, FaceGestureType.neutral));
    on<CaptureSmileSeriesRequested>((event, emit) => _captureSeries(emit, FaceGestureType.smile));
    on<CaptureAngrySeriesRequested>((event, emit) => _captureSeries(emit, FaceGestureType.angry));
    on<ResetFaceTest>((event, emit) => emit(const FaceInitial()));
  }

  final StartFaceCameraUseCase _startFaceCameraUseCase;
  final DetectFaceInPreviewUseCase _detectFaceInPreviewUseCase;
  final CaptureFaceSeriesUseCase _captureFaceSeriesUseCase;
  final BuildFinalFaceResultUseCase _buildFinalFaceResultUseCase;
  final DisposeFaceCameraUseCase _disposeFaceCameraUseCase;
  final FaceCameraDataSource _cameraDataSource;

  StreamSubscription<FaceDetectionStatus>? _previewSub;

  Future<void> _onInitialize(InitializeFaceTest event, Emitter<FaceTestState> emit) async {
    emit(const FaceLoading());
    final AppResult<void> init = await _startFaceCameraUseCase();
    await init.when(
      success: (_) async {
        _previewSub?.cancel();
        _previewSub = _detectFaceInPreviewUseCase().listen(
          (FaceDetectionStatus detection) => add(FaceDetectedInPreviewChanged(detection)),
        );
        emit(
          FaceCameraReady(
            cameraController: _cameraDataSource.cameraListenable.value,
            detectionStatus: const FaceDetectionStatus(faceDetected: false, withinGuide: false),
            completedSeries: state.completedSeries,
            finalResult: state.finalResult,
            latestSeries: state.latestSeries,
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
      ),
    );
  }

  Future<void> _captureSeries(Emitter<FaceTestState> emit, FaceGestureType type) async {
    final FaceDetectionStatus status = state.detectionStatus;
    if (!status.faceDetected || !status.withinGuide || !status.isStable) {
      emit(FaceWaitingForFace(
        cameraController: _cameraDataSource.cameraListenable.value,
        detectionStatus: state.detectionStatus,
        completedSeries: state.completedSeries,
        finalResult: state.finalResult,
        latestSeries: state.latestSeries,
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
      ),
    );

    final FaceCaptureRequest activeRequest = FaceCaptureRequest(
      gestureType: type,
      imageCount: 10,
    );

    final Duration timeoutWindow = Duration(
      seconds: ((activeRequest.maxAttempts * activeRequest.captureIntervalMs) / 1000).ceil() + 25,
    );

    final AppResult<FaceSeriesAnalysis> result = await _captureFaceSeriesUseCase(
      activeRequest,
    ).timeout(
      timeoutWindow,
      onTimeout: () => const Failure<FaceSeriesAnalysis>(
        AppError(message: 'Face capture timeout', code: 'face_capture_timeout'),
      ),
    );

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
          ),
        );
      },
      failure: (error) async => emit(FaceError(error.message)),
    );
  }

  @override
  Future<void> close() async {
    await _previewSub?.cancel();
    await _disposeFaceCameraUseCase();
    return super.close();
  }
}
