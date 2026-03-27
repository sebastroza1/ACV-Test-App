import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../../domain/entities/face_assessment.dart';
import 'face_capture_data_source.dart';

abstract class FacePreviewFaceDetectorDataSource {
  Stream<FaceDetectionStatus> watchFaceDetection();

  Future<void> dispose();
}

class MlKitFacePreviewFaceDetectorDataSource implements FacePreviewFaceDetectorDataSource {
  MlKitFacePreviewFaceDetectorDataSource({required FaceCameraDataSource cameraDataSource})
      : _cameraDataSource = cameraDataSource,
        _detector = FaceDetector(
          options: FaceDetectorOptions(
            performanceMode: FaceDetectorMode.fast,
            enableContours: false,
            enableLandmarks: false,
            enableClassification: false,
            minFaceSize: 0.12,
          ),
        );

  final FaceCameraDataSource _cameraDataSource;
  final FaceDetector _detector;
  final StreamController<FaceDetectionStatus> _controller = StreamController<FaceDetectionStatus>.broadcast();

  StreamSubscription<FacePreviewFrame>? _subscription;
  bool _running = false;

  @override
  Stream<FaceDetectionStatus> watchFaceDetection() {
    _subscription ??= _cameraDataSource.previewFrames().listen(_onFrame);
    return _controller.stream;
  }

  Future<void> _onFrame(FacePreviewFrame frame) async {
    if (_running) {
      return;
    }
    _running = true;
    try {
      final InputImage? inputImage = createInputImageFromPreviewFrame(frame);
      if (inputImage == null) {
        _controller.add(const FaceDetectionStatus(faceDetected: false, withinGuide: false));
        return;
      }
      final List<Face> faces = await _detector.processImage(inputImage);
      if (faces.isEmpty) {
        _controller.add(const FaceDetectionStatus(faceDetected: false, withinGuide: false));
        return;
      }

      final Rect box = faces.first.boundingBox;
      final Size imageSize = frame.previewSize;
      final Rect guide = Rect.fromCenter(
        center: Offset(imageSize.width / 2, imageSize.height / 2),
        width: imageSize.width * 0.55,
        height: imageSize.height * 0.7,
      );

      _controller.add(
        FaceDetectionStatus(
          faceDetected: true,
          withinGuide: guide.overlaps(box) && guide.contains(box.center),
        ),
      );
    } catch (_) {
      _controller.add(const FaceDetectionStatus(faceDetected: false, withinGuide: false));
    } finally {
      _running = false;
    }
  }

  @override
  Future<void> dispose() async {
    await _subscription?.cancel();
    await _detector.close();
    await _controller.close();
  }
}

class MockFacePreviewFaceDetectorDataSource implements FacePreviewFaceDetectorDataSource {
  final StreamController<FaceDetectionStatus> _controller = StreamController<FaceDetectionStatus>.broadcast();

  MockFacePreviewFaceDetectorDataSource() {
    Future<void>.microtask(
      () => _controller.add(const FaceDetectionStatus(faceDetected: true, withinGuide: true)),
    );
  }

  @override
  Future<void> dispose() async => _controller.close();

  @override
  Stream<FaceDetectionStatus> watchFaceDetection() => _controller.stream;
}
