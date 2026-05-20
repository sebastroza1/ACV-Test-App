import 'package:flutter/foundation.dart';

class FastTestSessionManager {
  int _sessionVersion = 0;
  bool _isInvalidated = false;

  int get sessionVersion => _sessionVersion;
  bool get isInvalidated => _isInvalidated;

  void restartSession({String reason = 'manual'}) {
    _sessionVersion += 1;
    _isInvalidated = false;
    debugPrint('test_session_restarted module=global reason=$reason session=$_sessionVersion');
  }

  void invalidateSession({required String module, String reason = 'back_navigation'}) {
    if (_isInvalidated) {
      return;
    }
    _isInvalidated = true;
    debugPrint('test_session_invalidated module=$module reason=$reason session=$_sessionVersion');
  }
}

