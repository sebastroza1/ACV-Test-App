import 'package:acv_test_app/core/utils/fast_visual_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('persists Speech observation status when FAST risk score is numerically low', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    final FastVisualPreferences fastVisualPreferences = FastVisualPreferences(preferences);

    await fastVisualPreferences.recordScore(
      FastModule.speech,
      24,
      visualStatus: FastVisualStatus.suspicion,
    );

    final FastDailyVisualState dailyState = fastVisualPreferences.loadDailyState();
    final List<FastHistoryRecord> history = fastVisualPreferences.loadHistory();

    expect(dailyState.speech, FastVisualStatus.suspicion);
    expect(history, hasLength(1));
    expect(history.single.module, FastModule.speech);
    expect(history.single.score, 24);
    expect(history.single.visualStatus, FastVisualStatus.suspicion);
    expect(fastVisualPreferences.statusForScore(history.single.score), FastVisualStatus.healthy);
  });
}
