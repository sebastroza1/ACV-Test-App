import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/errors/app_error.dart';
import '../../../../core/errors/app_result.dart';
import '../../../../core/utils/app_config.dart';
import '../../data/datasources/face_capture_data_source.dart';
import '../../data/datasources/face_landmark_data_source.dart';
import '../../data/datasources/face_preview_face_detector_data_source.dart';
import '../../data/datasources/facial_droop_model_data_source.dart';
import '../../domain/entities/face_assessment.dart';

class FaceDesktopValidatorPage extends StatefulWidget {
  const FaceDesktopValidatorPage({super.key});

  static const String routeName = '/face-desktop-validator';

  @override
  State<FaceDesktopValidatorPage> createState() => _FaceDesktopValidatorPageState();
}

class _FaceDesktopValidatorPageState extends State<FaceDesktopValidatorPage> {
  late final FaceCameraDataSource _camera;
  late final FaceLandmarkDataSource _landmarks;
  late final FacialDroopModelDataSource _model;
  late final FacePreviewFaceDetectorDataSource _previewDetector;
  late final FaceConfig _config;

  StreamSubscription<FaceDetectionStatus>? _previewSubscription;

  FaceDetectionStatus _previewStatus = const FaceDetectionStatus(faceDetected: false, withinGuide: false, isStable: false);
  bool _analysisRunning = false;
  String _activeState = 'idle';
  String? _cameraError;
  Map<String, dynamic>? _latestResult;
  final List<Map<String, dynamic>> _history = <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    _camera = getIt<FaceCameraDataSource>();
    _landmarks = getIt<FaceLandmarkDataSource>();
    _model = getIt<FacialDroopModelDataSource>();
    _previewDetector = getIt<FacePreviewFaceDetectorDataSource>();
    _config = getIt<AppConfig>().face;
    _init();
  }

  Future<void> _init() async {
    debugPrint('[FACE_DESKTOP] webcam_initialized start');
    try {
      await _camera.initializeFrontCamera();
      _previewSubscription = _previewDetector.watchFaceDetection().listen((FaceDetectionStatus status) {
        if (!mounted) {
          return;
        }
        setState(() {
          _previewStatus = status;
        });
      });
    } catch (error) {
      debugPrint('[FACE_DESKTOP] webcam_initialized_failed error=$error');
      if (!mounted) {
        return;
      }
      setState(() {
        _cameraError = '$error';
      });
    }
    if (!mounted) {
      return;
    }
    setState(() {});
    debugPrint('[FACE_DESKTOP] webcam_initialized success');
  }

  Future<void> _runSingle() async {
    if (_analysisRunning || !_cameraReady) {
      return;
    }
    final FaceFrame frame = await _camera.captureStill();
    await _runAnalysis(frames: <FaceFrame>[frame], mode: 'single');
  }

  Future<void> _runBurst(int count) async {
    if (_analysisRunning || !_cameraReady) {
      return;
    }
    final List<FaceFrame> frames = <FaceFrame>[];
    for (int i = 0; i < count; i++) {
      frames.add(await _camera.captureStill());
      await Future<void>.delayed(const Duration(milliseconds: 140));
    }
    await _runAnalysis(frames: frames, mode: 'burst_$count');
  }

  Future<void> _runAnalysis({required List<FaceFrame> frames, required String mode}) async {
    setState(() {
      _analysisRunning = true;
      _activeState = mode;
    });
    debugPrint('[FACE_DESKTOP] analysis_started mode=$mode frames=${frames.length}');

    final List<Map<String, dynamic>> items = <Map<String, dynamic>>[];
    for (int i = 0; i < frames.length; i++) {
      final FaceFrame frame = frames[i];
      final Map<String, dynamic> result = await _analyzeFrame(frame, i);
      items.add(result);
    }

    final List<Map<String, dynamic>> ok = items.where((Map<String, dynamic> e) => e['error'] == null).toList(growable: false);
    final double avgScore = ok.isEmpty
        ? 0
        : ok.map((Map<String, dynamic> e) => (e['final_score'] as num?)?.toDouble() ?? 0).reduce((double a, double b) => a + b) /
            ok.length;
    final double threshold = ok.isEmpty
        ? _config.classifierThreshold
        : ((ok.first['threshold_used'] as num?)?.toDouble() ?? _config.classifierThreshold);
    final String finalLabel = ok.isEmpty ? 'inconclusive' : (avgScore >= threshold ? 'palsy' : 'normal');

    final Map<String, dynamic> summary = <String, dynamic>{
      'mode': mode,
      'frames': items,
      'average_score': avgScore,
      'threshold_used': threshold,
      'final_label': finalLabel,
      'ok_count': ok.length,
      'total_count': items.length,
      'mismatch_reason_exact': ok.isEmpty ? 'no_successful_frames_in_series' : null,
      'timestamp': DateTime.now().toIso8601String(),
    };

    if (mounted) {
      setState(() {
        _analysisRunning = false;
        _activeState = 'idle';
        _latestResult = summary;
        _history.insert(0, summary);
        if (_history.length > 10) {
          _history.removeLast();
        }
      });
    }
    debugPrint('[FACE_DESKTOP] analysis_completed mode=$mode ok=${ok.length}/${items.length}');
  }

  Future<Map<String, dynamic>> _analyzeFrame(FaceFrame frame, int index) async {
    final AppResult<TrainingCompatiblePipelineDebug> debugResult = await _landmarks.compareTrainingCompatiblePipeline(frame);

    return debugResult.when(
      success: (TrainingCompatiblePipelineDebug debugData) async {
        final AppResult<FaceLandmarkExtractionResult> extraction = await _landmarks.extractLandmarks(frame);
        return extraction.when(
          success: (FaceLandmarkExtractionResult e) async {
            final AppResult<FacialDroopPrediction> pred = await _model.predict(e.vector);
            return pred.when(
              success: (FacialDroopPrediction p) {
                return <String, dynamic>{
                  'capture_index': index,
                  ...debugData.toJson(),
                  'raw_tflite_output': p.rawTfliteOutput,
                  'final_score': p.droopScore,
                  'threshold_used': p.thresholdUsed,
                  'final_label': p.label.name,
                  'mismatch_reason_exact': debugData.mismatchReasonExact,
                  'error': null,
                };
              },
              failure: (AppError error) {
                return <String, dynamic>{
                  'capture_index': index,
                  ...debugData.toJson(),
                  'raw_tflite_output': const <double>[],
                  'final_score': null,
                  'threshold_used': debugData.thresholdUsed,
                  'final_label': 'inconclusive',
                  'mismatch_reason_exact': error.message,
                  'error': error.code,
                };
              },
            );
          },
          failure: (AppError error) async {
            return <String, dynamic>{
              'capture_index': index,
              ...debugData.toJson(),
              'raw_tflite_output': const <double>[],
              'final_score': null,
              'threshold_used': debugData.thresholdUsed,
              'final_label': 'inconclusive',
              'mismatch_reason_exact': error.message,
              'error': error.code,
            };
          },
        );
      },
      failure: (AppError error) async {
        return <String, dynamic>{
          'capture_index': index,
          'landmark_provider': 'google_mlkit_face_mesh_detection',
          'expected_landmark_count': _config.expectedLandmarkCount,
          'actual_landmark_count': null,
          'expected_vector_length': _config.expectedVectorLength,
          'actual_vector_length_before_validation': null,
          'normalized_vector_min': null,
          'normalized_vector_max': null,
          'normalized_vector_mean_abs': null,
          'nan_count': null,
          'inf_count': null,
          'raw_tflite_output': const <double>[],
          'final_score': null,
          'threshold_used': _config.classifierThreshold,
          'final_label': 'inconclusive',
          'mismatch_reason_exact': error.message,
          'error': error.code,
        };
      },
    );
  }

  Future<void> _exportDebug() async {
    if (_latestResult == null || !_cameraReady) {
      return;
    }
    final Directory output = Directory('desktop_debug_outputs');
    if (!await output.exists()) {
      await output.create(recursive: true);
    }

    final File burstFile = File('${output.path}/burst_results.json');
    await burstFile.writeAsString(const JsonEncoder.withIndent('  ').convert(_latestResult), flush: true);

    final List<dynamic> frames = (_latestResult!['frames'] as List<dynamic>? ?? <dynamic>[]);
    if (frames.isNotEmpty) {
      final File features = File('${output.path}/debug_features.json');
      await features.writeAsString(const JsonEncoder.withIndent('  ').convert(frames.first), flush: true);
    }

    final FaceFrame imageFrame = await _camera.captureStill();
    final File imageFile = File('${output.path}/debug_face_image.jpg');
    await imageFile.writeAsBytes(imageFrame.bytes, flush: true);

    debugPrint('[FACE_DESKTOP] export_completed path=${output.path}');
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Exportado en ${output.path}')));
  }

  @override
  void dispose() {
    _previewSubscription?.cancel();
    _previewDetector.dispose();
    _camera.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final CameraController? controller = _camera.cameraListenable.value;
    final bool cameraReady = _cameraReady;

    return Scaffold(
      appBar: AppBar(title: const Text('Face Desktop Validator')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              flex: 3,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  if (controller != null && controller.value.isInitialized)
                    Center(child: _SquareCameraPreview(controller: controller))
                  else
                    const ColoredBox(color: Colors.black12),
                  Align(
                    alignment: Alignment.topCenter,
                    child: Container(
                      margin: const EdgeInsets.all(10),
                      padding: const EdgeInsets.all(8),
                      color: Colors.black54,
                      child: Text(
                        'detectado=${_previewStatus.faceDetected} centrado=${_previewStatus.withinGuide} estable=${_previewStatus.isStable}',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_cameraError != null)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(8),
                color: Colors.red.shade50,
                child: Text('Error de cámara: $_cameraError'),
              ),
            Wrap(
              spacing: 8,
              children: <Widget>[
                FilledButton(
                  onPressed: _analysisRunning || !cameraReady ? null : _runSingle,
                  child: const Text('Analizar frame único'),
                ),
                FilledButton(
                  onPressed: _analysisRunning || !cameraReady ? null : () => _runBurst(5),
                  child: const Text('Analizar ráfaga (5)'),
                ),
                FilledButton(
                  onPressed: _analysisRunning || !cameraReady ? null : () => _runBurst(10),
                  child: const Text('Analizar ráfaga (10)'),
                ),
                OutlinedButton(
                  onPressed: _analysisRunning || !cameraReady ? null : _exportDebug,
                  child: const Text('Exportar debug'),
                ),
                OutlinedButton(
                  onPressed: _analysisRunning
                      ? null
                      : () {
                          setState(() {
                            _latestResult = null;
                            _history.clear();
                          });
                        },
                  child: const Text('Limpiar resultados'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('estado_activo=$_activeState bloqueo_captura=$_analysisRunning'),
            const SizedBox(height: 8),
            Expanded(
              flex: 3,
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: _JsonPanel(title: 'Último resultado', jsonData: _latestResult),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _JsonPanel(title: 'Historial', jsonData: _history),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Nota desktop: en Windows, google_mlkit_face_mesh_detection puede no tener provider nativo; '
              'si ocurre MissingPluginException, se reportará en mismatch_reason_exact.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  bool get _cameraReady {
    final CameraController? c = _camera.cameraListenable.value;
    return c != null && c.value.isInitialized;
  }
}

class _JsonPanel extends StatelessWidget {
  const _JsonPanel({required this.title, required this.jsonData});

  final String title;
  final Object? jsonData;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const Divider(),
            Expanded(
              child: SingleChildScrollView(
                child: SelectableText(
                  const JsonEncoder.withIndent('  ').convert(jsonData),
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SquareCameraPreview extends StatelessWidget {
  const _SquareCameraPreview({required this.controller});

  final CameraController controller;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double side = constraints.maxWidth < constraints.maxHeight ? constraints.maxWidth : constraints.maxHeight;
        return SizedBox(
          width: side,
          height: side,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: ColoredBox(
              color: Colors.black,
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: controller.value.previewSize?.height ?? 720,
                  height: controller.value.previewSize?.width ?? 1280,
                  child: CameraPreview(controller),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
