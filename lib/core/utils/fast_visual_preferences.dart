import 'package:shared_preferences/shared_preferences.dart';

enum FastModule { face, arm, speech }

enum FastVisualStatus { none, healthy, suspicion, highRisk }

class FastDailyVisualState {
  const FastDailyVisualState({
    this.face = FastVisualStatus.none,
    this.arm = FastVisualStatus.none,
    this.speech = FastVisualStatus.none,
  });

  final FastVisualStatus face;
  final FastVisualStatus arm;
  final FastVisualStatus speech;

  FastVisualStatus statusFor(FastModule module) => switch (module) {
        FastModule.face => face,
        FastModule.arm => arm,
        FastModule.speech => speech,
      };
}

class FastVisualPreferences {
  FastVisualPreferences(this._preferences);

  final SharedPreferences _preferences;

  static const String _consentKey = 'fast_consent_accepted';
  static const String _dateKey = 'fast_visual_state_date';
  static const String _prefix = 'fast_visual_status_';

  bool get hasConsent => _preferences.getBool(_consentKey) ?? false;

  Future<void> setConsent(bool value) => _preferences.setBool(_consentKey, value);

  FastDailyVisualState loadDailyState() {
    _resetIfNewDay();
    return FastDailyVisualState(
      face: _read(FastModule.face),
      arm: _read(FastModule.arm),
      speech: _read(FastModule.speech),
    );
  }

  Future<void> recordScore(FastModule module, double score) async {
    _resetIfNewDay();
    final FastVisualStatus next = statusForScore(score);
    final FastVisualStatus current = _read(module);
    if (next.index > current.index) {
      await _preferences.setInt('$_prefix${module.name}', next.index);
    }
  }

  FastVisualStatus statusForScore(double score) {
    final double normalized = score.clamp(0, 100).toDouble();
    if (normalized >= 70) return FastVisualStatus.highRisk;
    if (normalized >= 40) return FastVisualStatus.suspicion;
    return FastVisualStatus.healthy;
  }

  FastVisualStatus _read(FastModule module) {
    final int value = _preferences.getInt('$_prefix${module.name}') ?? 0;
    return FastVisualStatus.values[value.clamp(0, FastVisualStatus.values.length - 1)];
  }

  void _resetIfNewDay() {
    final DateTime now = DateTime.now();
    final String today = '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    if (_preferences.getString(_dateKey) == today) return;
    for (final FastModule module in FastModule.values) {
      _preferences.remove('$_prefix${module.name}');
    }
    _preferences.setString(_dateKey, today);
  }
}

enum FastFlowMode { complete, standalone }
