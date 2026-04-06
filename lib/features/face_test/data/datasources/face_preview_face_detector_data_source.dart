import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../../domain/entities/face_assessment.dart';
import 'face_capture_data_source.dart';
import 'face_preview_context.dart';

abstract class FacePreviewFaceDetectorDataSource {
  Stream<FaceDetectionStatus> watchFaceDetection();

  Future<void> dispose();
}

class MlKitFacePreviewFaceDetectorDataSource implements FacePreviewFaceDetectorDataSource {
  MlKitFacePreviewFaceDetectorDataSource({required FaceCameraDataSource cameraDataSource, required FacePreviewContext previewContext})
      : _cameraDataSource = cameraDataSource,
        _previewContext = previewContext,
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
  final FacePreviewContext _previewContext;
  final FaceDetector _detector;
  final StreamController<FaceDetectionStatus> _controller = StreamController<FaceDetectionStatus>.broadcast();

  StreamSubscription<FacePreviewFrame>? _subscription;
  bool _running = false;
  final Queue<Rect> _recentBoxes = Queue<Rect>();

  @override
  Stream<FaceDetectionStatus> watchFaceDetection() {
    _subscription ??= _cameraDataSource.previewFrames().listen(_onFrame);
    debugPrint('[FACE_MESH] preview_detector_initialized');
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
        _previewContext.clear();
        _controller.add(const FaceDetectionStatus(faceDetected: false, withinGuide: false, hint: 'acerca el rostro'));
        return;
      }
      final List<Face> faces = await _detector.processImage(inputImage);
      if (faces.isEmpty) {
        _recentBoxes.clear();
        _previewContext.clear();
        _controller.add(const FaceDetectionStatus(faceDetected: false, withinGuide: false, hint: 'acerca el rostro'));
        return;
      }

      final Face mainFace = faces.reduce((Face a, Face b) {
        final double aArea = a.boundingBox.width * a.boundingBox.height;
        final double bArea = b.boundingBox.width * b.boundingBox.height;
        return aArea >= bArea ? a : b;
      });
      final Rect box = mainFace.boundingBox;
      final Size imageSize = frame.previewSize;
      final Rect guide = Rect.fromCenter(
        center: Offset(imageSize.width / 2, imageSize.height / 2),
        width: imageSize.width * 0.55,
        height: imageSize.height * 0.7,
      );
      final double faceAreaRatio = (box.width * box.height) / (imageSize.width * imageSize.height);
      final bool centered = guide.contains(box.center) && guide.overlaps(box);
      final bool tooSmall = faceAreaRatio < 0.14;
      final bool tooLarge = faceAreaRatio > 0.62;
      final bool extremeRoll = (mainFace.headEulerAngleZ ?? 0).abs() > 20;

      _recentBoxes.addLast(box);
      while (_recentBoxes.length > 5) {
        _recentBoxes.removeFirst();
      }
      final bool stable = _isStableWindow(_recentBoxes);

      String hint = 'rostro detectado correctamente';
      if (tooSmall) {
        hint = 'acerca el rostro';
      } else if (tooLarge) {
        hint = 'aléjate un poco';
      } else if (!centered) {
        hint = 'centra tu rostro en la guía';
      } else if (extremeRoll) {
        hint = 'endereza tu rostro';
      } else if (!stable) {
        hint = 'mantén el rostro quieto';
      }

      final bool withinGuide = centered && !tooSmall && !tooLarge && !extremeRoll;
      _previewContext.update(
        normalizedFaceRect: Rect.fromLTWH(
          (box.left / imageSize.width).clamp(0, 1).toDouble(),
          (box.top / imageSize.height).clamp(0, 1).toDouble(),
          (box.width / imageSize.width).clamp(0, 1).toDouble(),
          (box.height / imageSize.height).clamp(0, 1).toDouble(),
        ),
        stable: stable,
      );
      if (withinGuide) {
        debugPrint('[FACE_MESH] preview_face_detected_centered stable=$stable');
      }
      _controller.add(
        FaceDetectionStatus(
          faceDetected: true,
          withinGuide: withinGuide,
          isStable: stable,
          hint: hint,
        ),
      );
    } catch (error) {
      debugPrint('[FACE_ERROR][FACE_MESH] preview_detection_failed error=$error');
      _previewContext.clear();
      _controller.add(const FaceDetectionStatus(faceDetected: false, withinGuide: false, hint: 'reintentando detección'));
    } finally {
      _running = false;
    }
  }

  bool _isStableWindow(Queue<Rect> boxes) {
    if (boxes.length < 3) {
      return false;
    }
    final List<double> centerXs = boxes.map((Rect b) => b.center.dx).toList(growable: false);
    final List<double> centerYs = boxes.map((Rect b) => b.center.dy).toList(growable: false);
    final List<double> areas = boxes.map((Rect b) => b.width * b.height).toList(growable: false);

    double span(List<double> values) => values.reduce(math.max) - values.reduce(math.min);
    return span(centerXs) < 28 && span(centerYs) < 28 && span(areas) < 5000;
  }

  @override
  Future<void> dispose() async {
    debugPrint('[FACE_MESH] disposing_preview_detector');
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
