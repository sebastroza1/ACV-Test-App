import 'dart:async';
import 'dart:io';
import 'dart:ui' show Size;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:permission_handler/permission_handler.dart';

class FaceFrame {
  const FaceFrame({
    required this.bytes,
    this.width,
    this.height,
    this.rotationDegrees = 0,
  });

  final List<int> bytes;
  final int? width;
  final int? height;
  final int rotationDegrees;

  bool get hasImageData => bytes.isNotEmpty;
}

class FacePreviewFrame {
  const FacePreviewFrame({
    required this.image,
    required this.previewSize,
    required this.rotation,
  });

  final CameraImage image;
  final Size previewSize;
  final InputImageRotation rotation;
}

abstract class FaceCameraDataSource {
  ValueListenable<CameraController?> get cameraListenable;

  Future<void> initializeFrontCamera();

  Stream<FacePreviewFrame> previewFrames();

  Future<FaceFrame> captureStill();

  Future<void> dispose();
}

class CameraFaceDataSource implements FaceCameraDataSource {
  CameraFaceDataSource();

  final ValueNotifier<CameraController?> _controllerNotifier = ValueNotifier<CameraController?>(null);
  final StreamController<FacePreviewFrame> _previewController = StreamController<FacePreviewFrame>.broadcast();

  CameraController? _controller;
  bool _streaming = false;
  bool _busy = false;
  bool _capturing = false;

  @override
  ValueListenable<CameraController?> get cameraListenable => _controllerNotifier;

  @override
  Future<void> initializeFrontCamera() async {
    if (_controller != null) {
      return;
    }

    debugPrint('[FACE_CAMERA] requesting_camera_permission');
    final PermissionStatus status = await Permission.camera.request();
    debugPrint('[FACE_CAMERA] camera_permission_status=$status');
    if (!status.isGranted) {
      throw CameraException('face_camera_permission_denied', 'Camera permission denied.');
    }

    final List<CameraDescription> cameras;
    try {
      cameras = await availableCameras();
    } on MissingPluginException catch (error) {
      debugPrint('[FACE_ERROR][FACE_CAMERA] desktop_camera_plugin_missing error=$error');
      throw CameraException(
        'face_camera_plugin_missing',
        'No implementation found for availableCameras. Agrega/actualiza plugin desktop (camera_windows).',
      );
    }
    if (cameras.isEmpty) {
      throw CameraException('face_camera_not_found', 'No se detectaron cámaras disponibles.');
    }
    final CameraDescription selected = cameras.firstWhere(
      (CameraDescription camera) => camera.lensDirection == CameraLensDirection.front,
      orElse: () => cameras.first,
    );

    debugPrint('[FACE_CAMERA] initializing_front_camera name=${selected.name}');
    final CameraController controller = CameraController(
      selected,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888,
    );

    await controller.initialize();
    _controller = controller;
    _controllerNotifier.value = controller;
    debugPrint('[FACE_CAMERA] camera_initialized');
    await _startStreaming(controller);
  }

  Future<void> _startStreaming(CameraController controller) async {
    if (_streaming) {
      return;
    }
    _streaming = true;

    try {
      await controller.startImageStream((CameraImage image) {
        if (_busy || _previewController.isClosed) {
          return;
        }
        _busy = true;
        try {
          _previewController.add(
            FacePreviewFrame(
              image: image,
              previewSize: Size(
                image.width.toDouble(),
                image.height.toDouble(),
              ),
              rotation: _rotationFromController(controller.description.sensorOrientation),
            ),
          );
        } finally {
          _busy = false;
        }
      });
    } on AssertionError catch (error) {
      _streaming = false;
      debugPrint('[FACE_CAMERA] image_stream_not_supported_on_this_platform error=$error');
    } on CameraException catch (error) {
      _streaming = false;
      debugPrint('[FACE_CAMERA] image_stream_start_failed code=${error.code} description=${error.description}');
    }
  }

  @override
  Stream<FacePreviewFrame> previewFrames() => _previewController.stream;

  @override
  Future<FaceFrame> captureStill() async {
    final CameraController? controller = _controller;
    if (controller == null) {
      debugPrint('[FACE_ERROR][FACE_CAMERA] capture_requested_without_controller');
      return const FaceFrame(bytes: <int>[]);
    }

    while (_capturing || controller.value.isTakingPicture) {
      await Future<void>.delayed(const Duration(milliseconds: 40));
    }
    _capturing = true;

    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
        _streaming = false;
      }

      final XFile image = await controller.takePicture();
      final List<int> bytes = await image.readAsBytes();

      await _startStreaming(controller);
      await Future<void>.delayed(const Duration(milliseconds: 80));

      return FaceFrame(
        bytes: bytes,
        width: controller.value.previewSize?.width.toInt(),
        height: controller.value.previewSize?.height.toInt(),
        rotationDegrees: controller.description.sensorOrientation,
      );
    } catch (error) {
      debugPrint('[FACE_ERROR][FACE_CAMERA] capture_failed error=$error');
      return const FaceFrame(bytes: <int>[]);
    } finally {
      if (!_streaming && controller.value.isInitialized) {
        try {
          await _startStreaming(controller);
        } catch (error) {
          debugPrint('[FACE_ERROR][FACE_CAMERA] stream_restart_failed error=$error');
        }
      }
      _capturing = false;
    }
  }

  @override
  Future<void> dispose() async {
    debugPrint('[FACE_CAMERA] disposing_camera_resources');
    if (_streaming && _controller != null) {
      await _controller!.stopImageStream();
      _streaming = false;
    }
    await _controller?.dispose();
    _controller = null;
    _controllerNotifier.value = null;
    await _previewController.close();
    debugPrint('[FACE_CAMERA] camera_resources_released');
  }

  InputImageRotation _rotationFromController(int orientation) {
    return switch (orientation) {
      90 => InputImageRotation.rotation90deg,
      180 => InputImageRotation.rotation180deg,
      270 => InputImageRotation.rotation270deg,
      _ => InputImageRotation.rotation0deg,
    };
  }
}

class MockFaceDataSource implements FaceCameraDataSource {
  final ValueNotifier<CameraController?> _controller = ValueNotifier<CameraController?>(null);

  @override
  ValueListenable<CameraController?> get cameraListenable => _controller;

  @override
  Future<FaceFrame> captureStill() async {
    return const FaceFrame(bytes: <int>[1, 2, 3, 4], width: 640, height: 480);
  }

  @override
  Future<void> dispose() async {}

  @override
  Future<void> initializeFrontCamera() async {}

  @override
  Stream<FacePreviewFrame> previewFrames() => const Stream<FacePreviewFrame>.empty();
}

InputImage? createInputImageFromPreviewFrame(FacePreviewFrame frame) {
  final CameraImage image = frame.image;

  if (Platform.isAndroid) {
    if (image.planes.isEmpty) {
      return null;
    }

    final Uint8List bytes = image.planes.first.bytes;
    final InputImageMetadata metadata = InputImageMetadata(
      size: Size(image.width.toDouble(), image.height.toDouble()),
      rotation: frame.rotation,
      format: InputImageFormat.nv21,
      bytesPerRow: image.planes.first.bytesPerRow,
    );

    return InputImage.fromBytes(bytes: bytes, metadata: metadata);
  }

  if (Platform.isIOS) {
    if (image.planes.isEmpty) {
      return null;
    }

    final Uint8List bytes = image.planes.first.bytes;
    final InputImageMetadata metadata = InputImageMetadata(
      size: Size(image.width.toDouble(), image.height.toDouble()),
      rotation: frame.rotation,
      format: InputImageFormat.bgra8888,
      bytesPerRow: image.planes.first.bytesPerRow,
    );

    return InputImage.fromBytes(bytes: bytes, metadata: metadata);
  }

  return null;
}
