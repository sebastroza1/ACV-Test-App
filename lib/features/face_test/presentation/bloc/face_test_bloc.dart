import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/app_result.dart';
import '../../domain/entities/face_assessment.dart';
import '../../domain/entities/face_test_entities.dart';
import '../../domain/usecases/build_final_face_result_usecase.dart';
import '../../domain/usecases/capture_face_series_usecase.dart';
import '../../domain/usecases/detect_face_in_preview_usecase.dart';
import '../../domain/usecases/start_face_camera_usecase.dart';
import '../../domain/usecases/start_preview_detection_usecase.dart';
import '../../domain/usecases/stop_preview_detection_usecase.dart';

part 'face_test_event.dart';
part 'face_test_state.dart';

class FaceTestBloc extends Bloc<FaceTestEvent, FaceTestState> {
  FaceTestBloc({
    required StartFaceCameraUseCase startCameraUseCase,
    required StartPreviewDetectionUseCase startPreviewDetectionUseCase,
    required StopPreviewDetectionUseCase stopPreviewDetectionUseCase,
    required DetectFaceInPreviewUseCase detectFaceInPreviewUseCase,
    required CaptureFaceSeriesUseCase captureFaceSeriesUseCase,
    required BuildFinalFaceResultUseCase buildFinalFaceResultUseCase,
  })  : _startCameraUseCase = startCameraUseCase,
        _startPreviewDetectionUseCase = startPreviewDetectionUseCase,
        _stopPreviewDetectionUseCase = stopPreviewDetectionUseCase,
        _detectFaceInPreviewUseCase = detectFaceInPreviewUseCase,
        _captureFaceSeriesUseCase = captureFaceSeriesUseCase,
        _buildFinalFaceResultUseCase = buildFinalFaceResultUseCase,
        super(const FaceInitial()) {
    on<InitializeFaceTest>(_onInitialize);
    on<FaceDetectedInPreviewChanged>(_onFaceDetectedInPreviewChanged);
    on<CaptureNeutralSeriesRequested>(_onCaptureNeutralSeriesRequested);
    on<CaptureSmileSeriesRequested>(_onCaptureSmileSeriesRequested);
    on<CaptureAngrySeriesRequested>(_onCaptureAngrySeriesRequested);
    on<CaptureProgressUpdated>(_onCaptureProgressUpdated);
    on<ResetFaceTest>((event, emit) => emit(const FaceInitial()));
  }

  final StartFaceCameraUseCase _startCameraUseCase;
  final StartPreviewDetectionUseCase _startPreviewDetectionUseCase;
  final StopPreviewDetectionUseCase _stopPreviewDetectionUseCase;
  final DetectFaceInPreviewUseCase _detectFaceInPreviewUseCase;
  final CaptureFaceSeriesUseCase _captureFaceSeriesUseCase;
  final BuildFinalFaceResultUseCase _buildFinalFaceResultUseCase;

  StreamSubscription<FaceDetectionStatus>? _previewSubscription;

  Future<void> _onInitialize(InitializeFaceTest event, Emitter<FaceTestState> emit) async {
    emit(const FaceLoading());

    final AppResult<Object> result = await _startCameraUseCase();
    if (result is Failure<Object>) {
      emit(FaceError(result.error.message));
      return;
    }

    await _startPreviewDetectionUseCase();
    await _previewSubscription?.cancel();
    _previewSubscription = _detectFaceInPreviewUseCase().listen(
      (FaceDetectionStatus status) => add(FaceDetectedInPreviewChanged(status)),
    );

    emit(FaceCameraReady(data: state.data.copyWith(cameraController: (result as Success<Object>).data)));
  }

  void _onFaceDetectedInPreviewChanged(
    FaceDetectedInPreviewChanged event,
    Emitter<FaceTestState> emit,
  ) {
    final FaceDetectionStatus status = event.status;
    final FaceStateData data = state.data.copyWith(detectionStatus: status);
    if (status.canCapture) {
      emit(FaceReadyToCapture(data: data));
    } else {
      emit(FaceWaitingForFace(data: data));
    }
  }

  Future<void> _captureGesture(FaceGestureType type, Emitter<FaceTestState> emit) async {
    if (!state.data.detectionStatus.canCapture) {
      emit(FaceError('face_no_valid_position', data: state.data));
      return;
    }

    emit(FaceCapturingSeries(data: state.data.copyWith(currentGesture: type, captureProgress: 0)));

    final AppResult<FaceSeriesAnalysis> result = await _captureFaceSeriesUseCase(
      FaceCaptureRequest(gestureType: type),
      (int captured, int total) => add(CaptureProgressUpdated(captured: captured, total: total)),
    );

    if (result is Failure<FaceSeriesAnalysis>) {
      emit(FaceError(result.error.message, data: state.data));
      return;
    }

    final FaceSeriesAnalysis series = (result as Success<FaceSeriesAnalysis>).data;
    final Map<FaceGestureType, FaceSeriesAnalysis> allSeries = Map<FaceGestureType, FaceSeriesAnalysis>.from(state.data.seriesResults)
      ..[type] = series;

    emit(FaceSeriesCompleted(data: state.data.copyWith(seriesResults: allSeries, lastCompletedSeries: series, captureProgress: 1)));

    final AppResult<FaceTestResult> finalResult = await _buildFinalFaceResultUseCase(allSeries);
    if (finalResult is Success<FaceTestResult>) {
      final FaceAssessment assessment = FaceAssessment(
        predictedLabel: finalResult.data.finalFaceLabel,
        confidence: finalResult.data.globalAverageConfidence,
        score: (finalResult.data.globalAverageScore * 100).clamp(0, 100),
        controlledFailure: false,
        faceTestResult: finalResult.data,
      );
      if (finalResult.data.isCompleted) {
        emit(FaceAllSeriesCompleted(data: state.data.copyWith(finalResult: finalResult.data, assessment: assessment)));
      } else {
        emit(FaceCameraReady(data: state.data.copyWith(finalResult: finalResult.data, assessment: assessment)));
      }
    }
  }

  Future<void> _onCaptureNeutralSeriesRequested(
    CaptureNeutralSeriesRequested event,
    Emitter<FaceTestState> emit,
  ) async {
    await _captureGesture(FaceGestureType.neutral, emit);
  }

  Future<void> _onCaptureSmileSeriesRequested(
    CaptureSmileSeriesRequested event,
    Emitter<FaceTestState> emit,
  ) async {
    await _captureGesture(FaceGestureType.smile, emit);
  }

  Future<void> _onCaptureAngrySeriesRequested(
    CaptureAngrySeriesRequested event,
    Emitter<FaceTestState> emit,
  ) async {
    await _captureGesture(FaceGestureType.angry, emit);
  }

  void _onCaptureProgressUpdated(CaptureProgressUpdated event, Emitter<FaceTestState> emit) {
    emit(FaceCapturingSeries(data: state.data.copyWith(captureProgress: event.captured / event.total)));
  }

  @override
  Future<void> close() async {
    await _previewSubscription?.cancel();
    await _stopPreviewDetectionUseCase();
    return super.close();
  }
}
