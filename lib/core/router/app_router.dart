import 'package:flutter/material.dart';

import '../../features/arm_test/presentation/pages/arm_test_page.dart';
import '../../features/face_test/presentation/pages/face_test_page.dart';
import '../../features/result_test/presentation/pages/result_test_page.dart';
import '../../features/settings/presentation/pages/settings_page.dart';
import '../../features/speech_test/presentation/pages/speech_test_page.dart';

/// Router centralizado para navegación simple por rutas nombradas.
class AppRouter {
  static const speech = '/speech';
  static const face = '/face';
  static const arm = '/arm';
  static const result = '/result';
  static const settings = '/settings';

  static Route<dynamic> generateRoute(RouteSettings routeSettings) {
    switch (routeSettings.name) {
      case speech:
        return MaterialPageRoute(builder: (_) => const SpeechTestPage());
      case face:
        return MaterialPageRoute(builder: (_) => const FaceTestPage());
      case arm:
        return MaterialPageRoute(builder: (_) => const ArmTestPage());
      case result:
        return MaterialPageRoute(builder: (_) => const ResultTestPage());
      case settings:
        return MaterialPageRoute(builder: (_) => const SettingsPage());
      default:
        return MaterialPageRoute(builder: (_) => const SpeechTestPage());
    }
  }
}
