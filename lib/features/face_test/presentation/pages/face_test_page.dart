import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/utils/fast_test_session_manager.dart';
import '../../../speech_test/presentation/pages/speech_test_page.dart';
import '../../domain/entities/face_assessment.dart';
import '../bloc/face_test_bloc.dart';

class FaceTestPage extends StatefulWidget {
  const FaceTestPage({super.key});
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
    getIt<FastTestSessionManager>().restartSession(reason: 'face_started');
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
        backgroundColor: const Color(0xFF07111F),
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
                onContinue: () => _goToSpeak(state.result),
                onSkip: () => _goToSpeak(null),
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _handleBack() async {
    _isHandlingBack = true;
    getIt<FastTestSessionManager>().invalidateSession(module: 'face');
    await context.read<FaceTestBloc>().resetForExit();
    if (mounted) Navigator.of(context).pop();
  }

  void _goToSpeak(HybridFaceResult? result) {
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
    Navigator.of(context).pushNamed(
      SpeechTestPage.routeName,
      arguments: SpeechRoutePayload(faceAssessment: assessment),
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
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(children: <Widget>[
            const Expanded(
              child: Text('FACE híbrido', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700)),
            ),
            TextButton(onPressed: onSkip, child: const Text('Omitir')),
          ]),
          const Text(
            'Mire de frente y mantenga el rostro relajado',
            style: TextStyle(color: Color(0xFFB9C7D8), fontSize: 16),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: result == null ? _CameraPanel(state: state, onSwitch: onSwitch) : _ResultPanel(result: result),
          ),
          const SizedBox(height: 14),
          if (result == null) ...<Widget>[
            LinearProgressIndicator(
              value: state.validFrames / state.targetFrames,
              minHeight: 8,
              borderRadius: BorderRadius.circular(8),
              color: state.isValid ? const Color(0xFF42E695) : const Color(0xFFFFC857),
              backgroundColor: Colors.white12,
            ),
            const SizedBox(height: 8),
            Text(
              state.validFrames == 0 ? state.hint : '${state.hint} · ${state.validFrames}/${state.targetFrames}',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: state.isValid ? const Color(0xFF65F2AD) : Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'La medición comienza automáticamente cuando la postura es válida.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF91A3B7), fontSize: 12),
            ),
          ] else ...<Widget>[
            Row(children: <Widget>[
              Expanded(child: OutlinedButton(onPressed: onRetry, child: const Text('Repetir medición'))),
              const SizedBox(width: 12),
              Expanded(child: FilledButton(onPressed: onContinue, child: const Text('Continuar test FAST'))),
            ]),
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
      borderRadius: BorderRadius.circular(24),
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
            decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(14)),
            child: const Column(children: <Widget>[
              Text('• Mire de frente', style: TextStyle(color: Colors.white)),
              Text('• Mantenga el rostro relajado', style: TextStyle(color: Colors.white)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({required this.result});
  final HybridFaceResult result;

  @override
  Widget build(BuildContext context) {
    final bool alert = result.caidaFinal >= 0.45;
    final Color color = alert ? const Color(0xFFFF6B6B) : const Color(0xFF42E695);
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF111F31),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withValues(alpha: 0.7), width: 2),
      ),
      child: SingleChildScrollView(
        child: Column(children: <Widget>[
          Icon(alert ? Icons.warning_amber_rounded : Icons.check_circle_outline, color: color, size: 72),
          const SizedBox(height: 16),
          Text(result.resultadoTexto, textAlign: TextAlign.center,
              style: TextStyle(color: color, fontSize: 27, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          Text(result.mensajeResultado, textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 17)),
          const SizedBox(height: 14),
          const Text('No corresponde a diagnóstico médico. Se recomienda continuar el test FAST.',
              textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFB9C7D8))),
          if (kDebugMode) ...<Widget>[
            const Divider(height: 32, color: Colors.white24),
            _metric('Geometría', result.scoreGeometrico),
            _metric('Modelo caída', result.modeloCaida),
            _metric('Caída final', result.caidaFinal),
            _metric('Modelo central', result.modeloCentral),
            _metric('Central final', result.centralFinal),
            Text('Lado estimado: ${result.ladoEstimado}', style: const TextStyle(color: Colors.white70)),
          ],
        ]),
      ),
    );
  }

  Widget _metric(String label, double value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: <Widget>[
      Text(label, style: const TextStyle(color: Colors.white70)),
      Text('${(value * 100).toStringAsFixed(1)}%', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
    ]),
  );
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
      width: size.width * .46,
      height: size.height * .72,
    );
    final Path outside = Path()..addRect(Offset.zero & size)..addOval(oval)..fillType = PathFillType.evenOdd;
    canvas.drawPath(outside, Paint()..color = Colors.black.withValues(alpha: .42));
    canvas.drawOval(oval, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = valid ? const Color(0xFF42E695) : Colors.white);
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
