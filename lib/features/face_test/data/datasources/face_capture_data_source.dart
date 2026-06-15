import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

class FacePreviewFrame {
  const FacePreviewFrame({
    required this.nv21Bytes,
    required this.width,
    required this.height,
    required this.rotationDegrees,
  });

  final Uint8List nv21Bytes;
  final int width;
  final int height;
  final int rotationDegrees;
}

abstract class FaceCameraDataSource {
  ValueListenable<CameraController?> get cameraListenable;
  CameraLensDirection get activeLensDirection;

  Future<void> initializeFrontCamera();
  Future<void> switchCamera();
  Future<bool> canSwitchCamera();
  Stream<FacePreviewFrame> previewFrames();
  Future<void> dispose();
}

class CameraFaceDataSource implements FaceCameraDataSource {
  final ValueNotifier<CameraController?> _controllerNotifier =
      ValueNotifier<CameraController?>(null);
  final StreamController<FacePreviewFrame> _previewController =
      StreamController<FacePreviewFrame>.broadcast();

  CameraController? _controller;
  List<CameraDescription> _availableCameras = <CameraDescription>[];
  CameraLensDirection _activeLensDirection = CameraLensDirection.front;
  bool _streaming = false;
  bool _convertingFrame = false;
  bool _disposed = false;

  @override
  ValueListenable<CameraController?> get cameraListenable =>
      _controllerNotifier;

  @override
  CameraLensDirection get activeLensDirection => _activeLensDirection;

  @override
  Future<void> initializeFrontCamera() async {
    if (_controller != null) {
      return;
    }

    final PermissionStatus status = await Permission.camera.request();
    if (!status.isGranted) {
      throw CameraException(
        'face_camera_permission_denied',
        'Camera permission denied.',
      );
    }

    _availableCameras = await availableCameras();
    await _initializeCameraForLens(
      CameraLensDirection.front,
      fallbackToFirst: true,
    );
  }

  @override
  Future<bool> canSwitchCamera() async {
    if (_availableCameras.isEmpty) {
      _availableCameras = await availableCameras();
    }
    final Set<CameraLensDirection> supportedLens = _availableCameras
        .map((CameraDescription camera) => camera.lensDirection)
        .toSet();
    return supportedLens.contains(CameraLensDirection.front) &&
        supportedLens.contains(CameraLensDirection.back);
  }

  @override
  Future<void> switchCamera() async {
    if (!await canSwitchCamera()) {
      return;
    }
    final CameraLensDirection next =
        _activeLensDirection == CameraLensDirection.front
            ? CameraLensDirection.back
            : CameraLensDirection.front;
    await _initializeCameraForLens(next, fallbackToFirst: false);
  }

  Future<void> _initializeCameraForLens(
    CameraLensDirection lensDirection, {
    required bool fallbackToFirst,
  }) async {
    if (_availableCameras.isEmpty) {
      _availableCameras = await availableCameras();
    }
    if (_availableCameras.isEmpty) {
      throw CameraException(
        'face_camera_unavailable',
        'No camera available.',
      );
    }

    final CameraDescription selected = _availableCameras.firstWhere(
      (CameraDescription camera) => camera.lensDirection == lensDirection,
      orElse: () {
        if (fallbackToFirst) {
          return _availableCameras.first;
        }
        throw CameraException(
          'face_camera_lens_unavailable',
          'Requested camera lens is not available.',
        );
      },
    );

    final CameraController? previous = _controller;
    if (previous?.value.isStreamingImages ?? false) {
      await previous!.stopImageStream();
      _streaming = false;
    }
    await previous?.dispose();

    final CameraController controller = CameraController(
      selected,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup:
          Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888,
    );
    await controller.initialize();

    _controller = controller;
    _activeLensDirection = selected.lensDirection;
    _controllerNotifier.value = controller;
    await _startStreaming(controller);
  }

  Future<void> _startStreaming(CameraController controller) async {
    if (_streaming || !Platform.isAndroid) {
      return;
    }
    _streaming = true;

    await controller.startImageStream((CameraImage image) {
      if (_convertingFrame || _previewController.isClosed) {
        return;
      }
      _convertingFrame = true;
      try {
        final Uint8List nv21 = AndroidNv21Converter.convert(image);
        _previewController.add(
          FacePreviewFrame(
            nv21Bytes: nv21,
            width: image.width,
            height: image.height,
            rotationDegrees: controller.description.sensorOrientation,
          ),
        );
      } catch (error) {
        debugPrint('[FACE_CAMERA] frame_conversion_failed=$error');
      } finally {
        _convertingFrame = false;
      }
    });
  }

  @override
  Stream<FacePreviewFrame> previewFrames() => _previewController.stream;

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    if (_streaming && _controller != null) {
      await _controller!.stopImageStream();
      _streaming = false;
    }
    await _controller?.dispose();
    _controller = null;
    _controllerNotifier.value = null;
    await _previewController.close();
    _controllerNotifier.dispose();
  }
}

class AndroidNv21Converter {
  const AndroidNv21Converter._();

  static Uint8List convert(CameraImage image) {
    if (image.planes.isEmpty) {
      throw StateError('Camera frame has no image planes.');
    }

    final int width = image.width;
    final int height = image.height;
    final int ySize = width * height;
    final int chromaWidth = (width + 1) ~/ 2;
    final int chromaHeight = (height + 1) ~/ 2;
    final int expectedSize = ySize + chromaWidth * chromaHeight * 2;

    if (image.planes.length == 1) {
      final Plane plane = image.planes.first;
      final Uint8List bytes = plane.bytes;
      if (bytes.length < expectedSize) {
        throw StateError(
          'Invalid NV21 frame size: ${bytes.length}, expected $expectedSize.',
        );
      }
      if (plane.bytesPerRow == width && bytes.length == expectedSize) {
        return Uint8List.fromList(bytes);
      }

      final int rowStride = plane.bytesPerRow;
      final int chromaOffset = rowStride * height;
      if (bytes.length < chromaOffset + rowStride * chromaHeight) {
        throw StateError('Invalid padded NV21 camera frame.');
      }
      final Uint8List output = Uint8List(expectedSize);
      for (int row = 0; row < height; row++) {
        output.setRange(
          row * width,
          (row + 1) * width,
          bytes,
          row * rowStride,
        );
      }
      for (int row = 0; row < chromaHeight; row++) {
        output.setRange(
          ySize + row * width,
          ySize + (row + 1) * width,
          bytes,
          chromaOffset + row * rowStride,
        );
      }
      return output;
    }

    if (image.planes.length < 3) {
      throw StateError(
        'Unsupported Android camera plane count: ${image.planes.length}.',
      );
    }

    final Uint8List output = Uint8List(expectedSize);
    final Plane yPlane = image.planes[0];
    final Plane uPlane = image.planes[1];
    final Plane vPlane = image.planes[2];

    _copyLumaPlane(
      source: yPlane.bytes,
      destination: output,
      width: width,
      height: height,
      rowStride: yPlane.bytesPerRow,
      pixelStride: yPlane.bytesPerPixel ?? 1,
    );
    _copyChromaPlanesAsNv21(
      uPlane: uPlane,
      vPlane: vPlane,
      destination: output,
      destinationOffset: ySize,
      chromaWidth: chromaWidth,
      chromaHeight: chromaHeight,
    );
    return output;
  }

  static void _copyLumaPlane({
    required Uint8List source,
    required Uint8List destination,
    required int width,
    required int height,
    required int rowStride,
    required int pixelStride,
  }) {
    int destinationIndex = 0;
    for (int row = 0; row < height; row++) {
      final int rowStart = row * rowStride;
      for (int column = 0; column < width; column++) {
        destination[destinationIndex++] =
            source[rowStart + column * pixelStride];
      }
    }
  }

  static void _copyChromaPlanesAsNv21({
    required Plane uPlane,
    required Plane vPlane,
    required Uint8List destination,
    required int destinationOffset,
    required int chromaWidth,
    required int chromaHeight,
  }) {
    final int uPixelStride = uPlane.bytesPerPixel ?? 1;
    final int vPixelStride = vPlane.bytesPerPixel ?? 1;
    int destinationIndex = destinationOffset;

    for (int row = 0; row < chromaHeight; row++) {
      final int uRowStart = row * uPlane.bytesPerRow;
      final int vRowStart = row * vPlane.bytesPerRow;
      for (int column = 0; column < chromaWidth; column++) {
        destination[destinationIndex++] =
            vPlane.bytes[vRowStart + column * vPixelStride];
        destination[destinationIndex++] =
            uPlane.bytes[uRowStart + column * uPixelStride];
      }
    }
  }
}

class MockFaceDataSource implements FaceCameraDataSource {
  final ValueNotifier<CameraController?> _controller =
      ValueNotifier<CameraController?>(null);

  @override
  ValueListenable<CameraController?> get cameraListenable => _controller;

  @override
  CameraLensDirection get activeLensDirection => CameraLensDirection.front;

  @override
  Future<bool> canSwitchCamera() async => false;

  @override
  Future<void> dispose() async {
    _controller.dispose();
  }

  @override
  Future<void> initializeFrontCamera() async {}

  @override
  Future<void> switchCamera() async {}

  @override
  Stream<FacePreviewFrame> previewFrames() =>
      const Stream<FacePreviewFrame>.empty();
}
