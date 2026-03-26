import 'dart:async';

import 'package:camera/camera.dart';
import 'package:permission_handler/permission_handler.dart';

import 'face_capture_data_source.dart';

abstract class FaceCameraDataSource {
  Future<Object> initializeFrontCamera();
  Object? get controller;
  Stream<CameraImage> cameraImageStream();
  Future<FaceFrame> captureFrame();
  Future<void> stopImageStream();
  Future<void> dispose();
}

class CameraPluginFaceCameraDataSource implements FaceCameraDataSource {
  CameraController? _controller;
  final StreamController<CameraImage> _imageController = StreamController<CameraImage>.broadcast();

  @override
  Object? get controller => _controller;

  @override
  Future<Object> initializeFrontCamera() async {
    final PermissionStatus cameraPermission = await Permission.camera.request();
    if (!cameraPermission.isGranted) {
      throw CameraException('permission_denied', 'Camera permission denied');
    }

    final List<CameraDescription> cameras = await availableCameras();
    final CameraDescription selected = cameras.firstWhere(
      (CameraDescription c) => c.lensDirection == CameraLensDirection.front,
      orElse: () => cameras.first,
    );

    _controller = CameraController(
      selected,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );
    await _controller!.initialize();
    await _startImageStream();
    return _controller!;
  }

  Future<void> _startImageStream() async {
    if (_controller == null || _controller!.value.isStreamingImages) {
      return;
    }
    await _controller!.startImageStream((CameraImage image) {
      if (!_imageController.isClosed) {
        _imageController.add(image);
      }
    });
  }

  @override
  Stream<CameraImage> cameraImageStream() => _imageController.stream;

  @override
  Future<FaceFrame> captureFrame() async {
    if (_controller == null || !_controller!.value.isInitialized) {
      return const FaceFrame(bytes: <int>[]);
    }

    if (_controller!.value.isStreamingImages) {
      await _controller!.stopImageStream();
    }

    final XFile picture = await _controller!.takePicture();
    final List<int> bytes = await picture.readAsBytes();
    await _startImageStream();

    return FaceFrame(
      bytes: bytes,
      path: picture.path,
      width: _controller!.value.previewSize?.width.toInt(),
      height: _controller!.value.previewSize?.height.toInt(),
      rotationDegrees: _controller!.description.sensorOrientation,
    );
  }

  @override
  Future<void> stopImageStream() async {
    if (_controller != null && _controller!.value.isStreamingImages) {
      await _controller!.stopImageStream();
    }
  }

  @override
  Future<void> dispose() async {
    await stopImageStream();
    await _controller?.dispose();
    _controller = null;
    await _imageController.close();
  }
}

class MockFaceCameraDataSource implements FaceCameraDataSource {
  @override
  Future<Object> initializeFrontCamera() async => Object();

  @override
  Object? get controller => null;

  @override
  Stream<CameraImage> cameraImageStream() => const Stream<CameraImage>.empty();

  @override
  Future<FaceFrame> captureFrame() async => const FaceFrame(bytes: <int>[1, 2, 3], width: 640, height: 480);

  @override
  Future<void> dispose() async {}

  @override
  Future<void> stopImageStream() async {}
}
