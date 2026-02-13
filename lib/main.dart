import 'package:flutter/material.dart';

import 'app.dart';
import 'core/di/injection_container.dart';

/// Punto de entrada principal.
/// Inicializa dependencias globales antes de dibujar UI.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await configureDependencies();
  runApp(const AcvTestApp());
}
