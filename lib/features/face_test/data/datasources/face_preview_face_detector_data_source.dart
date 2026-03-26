import 'dart:async';
import 'dart:typed_data';
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../../domain/entities/face_test_entities.dart';

abstract class FacePreviewFaceDetectorDataSource {
  Stream<FaceDetectionStatus> bindPreviewStream(Stream<CameraImage> stream);
  Future<void> dispose();
}

class MlKitFacePreviewFaceDetectorDataSource implements FacePreviewFaceDetectorDataSource {
  MlKitFacePreviewFaceDetectorDataSource()
      : _detector = FaceDetector(
          options: FaceDetectorOptions(
            performanceMode: FaceDetectorMode.fast,
            enableContours: false,
            enableClassification: false,
          ),
        );

  final FaceDetector _detector;
  bool _busy = false;

  @override
  Stream<FaceDetectionStatus> bindPreviewStream(Stream<CameraImage> stream) {
    return stream.asyncMap((CameraImage image) async {
      if (_busy) {
        return const FaceDetectionStatus(faceDetected: false, faceInsideGuide: false);
      }
      _busy = true;
      try {
        final InputImage? inputImage = _toInputImage(image);
        if (inputImage == null) {
          return const FaceDetectionStatus(faceDetected: false, faceInsideGuide: false);
        }
        final List<Face> faces = await _detector.processImage(inputImage);
        if (faces.isEmpty) {
          return const FaceDetectionStatus(faceDetected: false, faceInsideGuide: false);
        }
        final Face primary = faces.first;
        final bool centered = _isWithinGuide(primary.boundingBox, image.width.toDouble(), image.height.toDouble());
        return FaceDetectionStatus(
          faceDetected: true,
          faceInsideGuide: centered,
          faceCount: faces.length,
        );
      } finally {
        _busy = false;
      }
    });
  }

  bool _isWithinGuide(Rect box, double width, double height) {
    final double cx = box.center.dx / width;
    final double cy = box.center.dy / height;
    final bool centerInside = (cx > 0.3 && cx < 0.7) && (cy > 0.25 && cy < 0.75);
    final bool properSize = (box.width / width) > 0.2 && (box.height / height) > 0.2;
    return centerInside && properSize;
  }

  InputImage? _toInputImage(CameraImage image) {
    try {
      final WriteBuffer allBytes = WriteBuffer();
      for (final Plane plane in image.planes) {
        allBytes.putUint8List(plane.bytes);
      }
      final Uint8List bytes = allBytes.done().buffer.asUint8List();
      final InputImageMetadata metadata = InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: InputImageRotation.rotation0deg,
        format: InputImageFormat.yuv420,
        bytesPerRow: image.planes.first.bytesPerRow,
      );
      return InputImage.fromBytes(bytes: bytes, metadata: metadata);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> dispose() => _detector.close();
}

class MockFacePreviewFaceDetectorDataSource implements FacePreviewFaceDetectorDataSource {
  @override
  Stream<FaceDetectionStatus> bindPreviewStream(Stream<CameraImage> stream) async* {
    yield const FaceDetectionStatus(faceDetected: true, faceInsideGuide: true, faceCount: 1);
  }

  @override
  Future<void> dispose() async {}
}
