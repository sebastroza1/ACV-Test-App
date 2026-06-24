import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/presentation/home_screen.dart';
import '../../../../core/utils/fast_test_session_manager.dart';
import '../../../../core/utils/fast_visual_preferences.dart';
import '../../../arm_test/presentation/models/arm_route_payload.dart';
import '../../../arm_test/presentation/pages/arm_test_page.dart';
import '../../domain/entities/face_assessment.dart';
import '../bloc/face_test_bloc.dart';

class FaceRoutePayload {
  const FaceRoutePayload({this.mode = FastFlowMode.complete});
  final FastFlowMode mode;
}

class FaceTestPage extends StatefulWidget {
  const FaceTestPage({required this.payload, super.key});
  final FaceRoutePayload payload;
  static const String routeName = '/face';

  @override
  State<FaceTestPage> createState() => _FaceTestPageState();
}

class _FaceTestPageState extends State<FaceTestPage> {
  bool _isHandlingBack = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    if (widget.payload.mode == FastFlowMode.complete) {
      getIt<FastTestSessionManager>().restartSession(reason: 'fast_flow_started');
    }
    context.read<FaceTestBloc>().add(const InitializeFaceTest());
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) async {
        if (!didPop && !_isHandlingBack) await _handleBack();
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: SafeArea(
          child: BlocBuilder<FaceTestBloc, FaceTestState>(
            builder: (BuildContext context, FaceTestState state) {
              if (state is FaceInitial || state is FaceLoading) {
                return const Center(child: CircularProgressIndicator());
              }
              if (state is FaceError) {
                return _ErrorView(message: state.message, onRetry: () {
                  context.read<FaceTestBloc>().add(const InitializeFaceTest());
                });
              }
              return _FaceContent(
                state: state,
                onSwitch: state.canFlipCamera
                    ? () => context.read<FaceTestBloc>().add(const ToggleCameraRequested())
                    : null,
                onRetry: () => context.read<FaceTestBloc>().add(const RetryFaceMeasurement()),
                onContinue: () => _finishFace(state.result),
                onSkip: () => _finishFace(null),
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _handleBack() async {
    _isHandlingBack = true;
    if (widget.payload.mode == FastFlowMode.complete) {
      final bool exit = await _confirmExitFastFlow();
      if (!exit) {
        _isHandlingBack = false;
        return;
      }
    }
    getIt<FastTestSessionManager>().invalidateSession(module: 'face');
    await context.read<FaceTestBloc>().resetForExit();
    if (!mounted) return;
    if (widget.payload.mode == FastFlowMode.complete) {
      Navigator.of(context).pushNamedAndRemoveUntil(
        HomeScreen.routeName,
        (Route<dynamic> route) => false,
      );
      return;
    }
    Navigator.of(context).pop();
  }

  Future<bool> _confirmExitFastFlow() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('¿Deseas salir de la prueba?'),
        content: const Text('Se perderá el progreso actual.'),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Salir')),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _finishFace(HybridFaceResult? result) async {
    final FaceAssessment assessment = result == null
        ? const FaceAssessment(
            predictedLabel: 'inconclusive', confidence: 0, score: 0, controlledFailure: true)
        : FaceAssessment(
            predictedLabel: result.resultadoTexto,
            confidence: result.caidaFinal,
            score: result.caidaFinal * 100,
            controlledFailure: result.resultadoTexto == 'REPETIR',
            hybridResult: result,
          );
    if (result != null && widget.payload.mode == FastFlowMode.standalone) {
      await getIt<FastVisualPreferences>().recordScore(
        FastModule.face,
        assessment.score,
        internalScore: assessment.score,
        riskScore: assessment.score,
        qualityStatus: assessment.controlledFailure ? 'repeat' : 'completed',
        metadataJson: <String, dynamic>{
          'confidence': assessment.confidence,
          'controlledFailure': assessment.controlledFailure,
          'caidaFinal': result.caidaFinal,
        },
      );
    }
    if (!mounted) return;
    if (widget.payload.mode == FastFlowMode.standalone) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pushNamed(
      ArmTestPage.routeName,
      arguments: ArmRoutePayload(faceAssessment: assessment, faceSkipped: result == null),
    );
  }
}

class _FaceContent extends StatelessWidget {
  const _FaceContent({
    required this.state,
    required this.onSwitch,
    required this.onRetry,
    required this.onContinue,
    required this.onSkip,
  });

  final FaceTestState state;
  final VoidCallback? onSwitch;
  final VoidCallback onRetry;
  final VoidCallback onContinue;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final HybridFaceResult? result = state.result;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(children: <Widget>[
            const Expanded(
              child: Text(
                'Evaluación facial',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
            ),
            TextButton(onPressed: onSkip, child: const Text('Omitir')),
          ]),
          const Text(
            'Coloca tu rostro dentro del óvalo, mira de frente y mantén el rostro relajado.',
            style: TextStyle(color: Colors.black54, fontSize: 16),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: result == null
                ? _CameraPanel(state: state, onSwitch: onSwitch)
                : _ResultPanel(resultText: result.resultadoTexto),
          ),
          const SizedBox(height: 14),
          if (result == null) ...<Widget>[
            LinearProgressIndicator(
              value: state.validFrames / state.targetFrames,
              minHeight: 6,
              borderRadius: BorderRadius.circular(6),
              color: state.isValid ? Colors.green.shade600 : Theme.of(context).colorScheme.primary,
              backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
            ),
            const SizedBox(height: 8),
            Text(
              state.isValid
                  ? state.validFrames == 0
                      ? 'Mantén la posición unos segundos'
                      : 'Capturando medición facial…'
                  : state.faceDetected
                      ? state.hint
                      : 'Coloca tu rostro dentro del óvalo',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: state.isValid ? Colors.green.shade800 : Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'La medición comienza automáticamente.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black54, fontSize: 12),
            ),
          ] else ...<Widget>[
            FilledButton.icon(
              onPressed: onContinue,
              icon: const Icon(Icons.arrow_forward_rounded),
              label: const Text('Continuar test FAST'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Repetir medición'),
            ),
          ],
        ],
      ),
    );
  }
}

class _CameraPanel extends StatelessWidget {
  const _CameraPanel({required this.state, required this.onSwitch});
  final FaceTestState state;
  final VoidCallback? onSwitch;

  @override
  Widget build(BuildContext context) {
    final CameraController? controller = state.cameraController;
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Stack(fit: StackFit.expand, children: <Widget>[
        if (controller != null && controller.value.isInitialized)
          _CameraPreviewCrop(controller: controller)
        else
          const ColoredBox(color: Colors.black),
        ColoredBox(color: Colors.black.withValues(alpha: 0.12)),
        CustomPaint(painter: _OvalPainter(valid: state.isValid)),
        Positioned(
          top: 12,
          right: 12,
          child: IconButton.filledTonal(
            onPressed: onSwitch,
            tooltip: 'Cambiar cámara',
            icon: const Icon(Icons.cameraswitch_rounded),
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: 20,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.62),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Column(children: <Widget>[
              Text('Mira de frente', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              SizedBox(height: 3),
              Text('Mantén el rostro relajado', style: TextStyle(color: Colors.white)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({required this.resultText});

  final String resultText;

  @override
  Widget build(BuildContext context) {
    final _FaceResultCopy copy = _FaceResultCopy.from(resultText);
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: copy.color.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(color: copy.color.withValues(alpha: 0.35)),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(children: <Widget>[
          Icon(copy.icon, color: copy.color, size: 72),
          const SizedBox(height: 16),
          Text(
            copy.title,
            textAlign: TextAlign.center,
            style: TextStyle(color: copy.color, fontSize: 27, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Text(
            copy.message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 14),
          Text(
            copy.secondary,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.black54),
          ),
        ]),
      ),
    );
  }
}

class _FaceResultCopy {
  const _FaceResultCopy(this.title, this.message, this.secondary, this.color, this.icon);

  final String title;
  final String message;
  final String secondary;
  final Color color;
  final IconData icon;

  factory _FaceResultCopy.from(String result) => switch (result) {
        'FACE NEGATIVO' => const _FaceResultCopy(
            'FACE NEGATIVO',
            'No se observaron signos faciales relevantes en esta medición.',
            'Continúa con el resto del test FAST.',
            Color(0xFF2E7D32),
            Icons.check_circle_outline_rounded,
          ),
        'REPETIR' => const _FaceResultCopy(
            'REPETIR MEDICIÓN',
            'La medición facial no fue concluyente.',
            'Vuelve a intentarlo mirando de frente y manteniendo el rostro relajado.',
            Color(0xFFED6C02),
            Icons.refresh_rounded,
          ),
        'FACE SOSPECHOSO' => const _FaceResultCopy(
            'FACE SOSPECHOSO',
            'Se observaron posibles signos de asimetría facial.',
            'Continúa con el test FAST para evaluar otros signos.',
            Color(0xFFED6C02),
            Icons.info_outline_rounded,
          ),
        'FACE POSITIVO' => const _FaceResultCopy(
            'FACE POSITIVO',
            'Se observaron signos faciales compatibles con alerta FAST.',
            'Esta aplicación no entrega un diagnóstico médico. Si los signos persisten o hay otros síntomas, busca ayuda de emergencia.',
            Color(0xFFC62828),
            Icons.warning_amber_rounded,
          ),
        'SOSPECHA ALTA' => const _FaceResultCopy(
            'SOSPECHA ALTA',
            'Se observaron signos faciales de alta sospecha.',
            'Esto no confirma un ACV, pero puede ser una señal de alerta. Continúa el test FAST y considera buscar atención médica inmediata.',
            Color(0xFFC62828),
            Icons.warning_amber_rounded,
          ),
        _ => const _FaceResultCopy(
            'REPETIR MEDICIÓN',
            'La medición facial no fue concluyente.',
            'Vuelve a intentarlo mirando de frente y manteniendo el rostro relajado.',
            Color(0xFFED6C02),
            Icons.refresh_rounded,
          ),
      };
}

class _CameraPreviewCrop extends StatelessWidget {
  const _CameraPreviewCrop({required this.controller});
  final CameraController controller;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, BoxConstraints constraints) {
    final Size preview = controller.value.previewSize ?? const Size(1, 1);
    final double scale = (preview.height / preview.width) / (constraints.maxWidth / constraints.maxHeight);
    return Transform.scale(scale: scale < 1 ? 1 / scale : scale, child: CameraPreview(controller));
  });
}

class _OvalPainter extends CustomPainter {
  const _OvalPainter({required this.valid});
  final bool valid;
  @override
  void paint(Canvas canvas, Size size) {
    final Rect oval = Rect.fromCenter(
      center: Offset(size.width * .50, size.height * .47),
      width: size.width * .74,
      height: size.height * .78,
    );
    final Path outside = Path()..addRect(Offset.zero & size)..addOval(oval)..fillType = PathFillType.evenOdd;
    canvas.drawPath(outside, Paint()..color = Colors.black.withValues(alpha: .42));
    canvas.drawOval(oval, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..color = valid ? const Color(0xFF4CAF50) : Colors.white);
  }
  @override
  bool shouldRepaint(covariant _OvalPainter oldDelegate) => oldDelegate.valid != valid;
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(child: Padding(
    padding: const EdgeInsets.all(24),
    child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
      const Icon(Icons.error_outline, color: Colors.redAccent, size: 56),
      const SizedBox(height: 12),
      Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
      const SizedBox(height: 16),
      FilledButton(onPressed: onRetry, child: const Text('Reintentar')),
    ]),
  ));
}
