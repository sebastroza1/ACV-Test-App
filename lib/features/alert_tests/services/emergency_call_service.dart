import 'package:url_launcher/url_launcher.dart';

class EmergencyCallService {
  static const String samuNumber = '131';

  Future<bool> openSamuDialer() {
    return launchUrl(
      Uri(scheme: 'tel', path: samuNumber),
      mode: LaunchMode.externalApplication,
    );
  }
}
