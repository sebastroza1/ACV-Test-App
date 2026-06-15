part of 'face_test_bloc.dart';

sealed class FaceTestState extends Equatable {
  const FaceTestState({
    this.cameraController,
    this.faceDetected = false,
    this.isValid = false,
    this.hint = 'Coloque su rostro dentro del óvalo',
    this.validFrames = 0,
    this.targetFrames = HybridFaceService.smoothFrames,
    this.result,
    this.canFlipCamera = false,
    this.activeLensDirection = CameraLensDirection.front,
  });

  final CameraController? cameraController;
  final bool faceDetected;
  final bool isValid;
  final String hint;
  final int validFrames;
  final int targetFrames;
  final HybridFaceResult? result;
  final bool canFlipCamera;
  final CameraLensDirection activeLensDirection;

  @override
  List<Object?> get props => <Object?>[
        cameraController,
        faceDetected,
        isValid,
        hint,
        validFrames,
        targetFrames,
        result,
        canFlipCamera,
        activeLensDirection,
      ];
}

class FaceInitial extends FaceTestState {
  const FaceInitial();
}

class FaceLoading extends FaceTestState {
  const FaceLoading();
}

class FaceCameraReady extends FaceTestState {
  const FaceCameraReady({
    required super.cameraController,
    required super.faceDetected,
    required super.isValid,
    required super.hint,
    required super.validFrames,
    required super.targetFrames,
    required super.result,
    required super.canFlipCamera,
    required super.activeLensDirection,
  });
}

class FaceError extends FaceTestState {
  const FaceError(this.message);

  final String message;

  @override
  List<Object?> get props => <Object?>[message];
}
