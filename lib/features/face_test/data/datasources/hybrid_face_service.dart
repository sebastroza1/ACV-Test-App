import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/entities/face_assessment.dart';
import '../processors/hybrid_face_analyzer.dart';
import 'face_capture_data_source.dart';

class HybridFaceLiveState {
  const HybridFaceLiveState({
    required this.faceDetected,
    required this.isValid,
    required this.hint,
    required this.validFrames,
    required this.targetFrames,
    this.result,
    this.error,
  });

  final bool faceDetected;
  final bool isValid;
  final String hint;
  final int validFrames;
  final int targetFrames;
  final HybridFaceResult? result;
  final String? error;
}

class HybridFaceService {
  HybridFaceService({
    required FaceCameraDataSource camera,
    required HybridFaceAnalyzer analyzer,
  })  : _camera = camera,
        _analyzer = analyzer;

  static const int smoothFrames = 12;
  static const MethodChannel _channel = MethodChannel('acv_test_app/face_landmarker');

  final FaceCameraDataSource _camera;
  final HybridFaceAnalyzer _analyzer;
  final StreamController<HybridFaceLiveState> _states =
      StreamController<HybridFaceLiveState>.broadcast();
  final List<HybridFaceMeasurement> _valid = <HybridFaceMeasurement>[];

  StreamSubscription<FacePreviewFrame>? _frames;
  bool _processing = false;
  bool _completed = false;
  bool _initialized = false;
  bool _disposed = false;
  int _lastProcessedMs = 0;

  ValueListenable<CameraController?> get cameraListenable => _camera.cameraListenable;
  CameraLensDirection get activeLensDirection => _camera.activeLensDirection;
  Stream<HybridFaceLiveState> get states => _states.stream;

  Future<void> initialize() async {
    if (_initialized) {
      retry();
      return;
    }
    if (_disposed) {
      throw StateError('HybridFaceService has already been disposed.');
    }
    _valid.clear();
    _completed = false;
    await _analyzer.initialize();
    await _channel.invokeMethod<void>('initialize');
    await _camera.initializeFrontCamera();
    _initialized = true;
    _frames = _camera.previewFrames().listen(_processFrame);
    _states.add(const HybridFaceLiveState(
      faceDetected: false,
      isValid: false,
      hint: 'Coloque su rostro dentro del óvalo',
      validFrames: 0,
      targetFrames: smoothFrames,
    ));
  }

  Future<void> _processFrame(FacePreviewFrame frame) async {
    final int now = DateTime.now().millisecondsSinceEpoch;
    if (_processing || _completed || now - _lastProcessedMs < 110) return;
    _processing = true;
    _lastProcessedMs = now;
    try {
      final Map<dynamic, dynamic>? response = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'detect',
        <String, Object>{
          'bytes': frame.nv21Bytes,
          'width': frame.width,
          'height': frame.height,
          'rotation': frame.rotationDegrees,
          'mirrored': _camera.activeLensDirection == CameraLensDirection.front,
          'timestampMs': now,
        },
      );
      final bool detected = response?['detected'] == true;
      if (!detected) {
        _resetInvalid('Coloque su rostro dentro del óvalo', faceDetected: false);
        return;
      }
      final List<dynamic> raw = response?['landmarks'] as List<dynamic>? ?? const <dynamic>[];
      final List<FacePoint> points = raw.map((dynamic value) {
        final List<dynamic> point = value as List<dynamic>;
        return FacePoint(
          (point[0] as num).toDouble(),
          (point[1] as num).toDouble(),
          (point[2] as num).toDouble(),
        );
      }).toList(growable: false);
      final HybridFaceFrameResult analysis = _analyzer.analyze(points);
      if (!analysis.quality.isValid || analysis.measurement == null) {
        _resetInvalid(analysis.quality.hint, faceDetected: analysis.quality.faceDetected);
        return;
      }
      _valid.add(analysis.measurement!);
      if (_valid.length >= smoothFrames) {
        _completed = true;
        _states.add(HybridFaceLiveState(
          faceDetected: true,
          isValid: true,
          hint: 'Medición completada',
          validFrames: smoothFrames,
          targetFrames: smoothFrames,
          result: _buildResult(),
        ));
      } else {
        _states.add(HybridFaceLiveState(
          faceDetected: true,
          isValid: true,
          hint: 'Capturando rostro correctamente',
          validFrames: _valid.length,
          targetFrames: smoothFrames,
        ));
      }
    } on PlatformException catch (error) {
      _valid.clear();
      debugPrint('[FACE_HYBRID] native_error code=${error.code} message=${error.message}');
      _states.add(HybridFaceLiveState(
        faceDetected: false,
        isValid: false,
        hint: 'No fue posible analizar el rostro',
        validFrames: 0,
        targetFrames: smoothFrames,
        error: error.message ?? error.code,
      ));
    } catch (error) {
      _valid.clear();
      debugPrint('[FACE_HYBRID] frame_error=$error');
      _states.add(HybridFaceLiveState(
        faceDetected: false,
        isValid: false,
        hint: 'No fue posible analizar el rostro',
        validFrames: 0,
        targetFrames: smoothFrames,
        error: error.toString(),
      ));
    } finally {
      _processing = false;
    }
  }

  void _resetInvalid(String hint, {required bool faceDetected}) {
    _valid.clear();
    _states.add(HybridFaceLiveState(
      faceDetected: faceDetected,
      isValid: false,
      hint: hint,
      validFrames: 0,
      targetFrames: smoothFrames,
    ));
  }

  HybridFaceResult _buildResult() {
    return HybridFaceAnalyzer.summarize(_valid);
  }

  Future<bool> canSwitchCamera() => _camera.canSwitchCamera();

  Future<void> switchCamera() async {
    _valid.clear();
    _completed = false;
    await _camera.switchCamera();
    _states.add(const HybridFaceLiveState(
      faceDetected: false,
      isValid: false,
      hint: 'Coloque su rostro dentro del óvalo',
      validFrames: 0,
      targetFrames: smoothFrames,
    ));
  }

  void retry() {
    _valid.clear();
    _completed = false;
    _states.add(const HybridFaceLiveState(
      faceDetected: false,
      isValid: false,
      hint: 'Coloque su rostro dentro del óvalo',
      validFrames: 0,
      targetFrames: smoothFrames,
    ));
  }

  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await _frames?.cancel();
    _frames = null;
    await _camera.dispose();
    await _channel.invokeMethod<void>('dispose');
    _analyzer.dispose();
    await _states.close();
  }
}
