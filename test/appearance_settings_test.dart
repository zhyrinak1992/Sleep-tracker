import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sleep_tracker/data/appearance_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('four positions remain unique and swap on duplicate selection', () {
    final moved = replaceHomeMetric(defaultHomeMetrics, 0, HomeMetric.sunset);
    expect(moved, [HomeMetric.sunset, HomeMetric.temperature, HomeMetric.sunrise, HomeMetric.moon]);
    expect(parseHomeMetrics(['moon','moon','temperature','weather']), defaultHomeMetrics);
    expect(parseHomeMetrics(['moon','temperature','unknown','weather']), defaultHomeMetrics);
  });
  test('font and panel persist', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = AppearanceSettings.instance;
    await settings.load();
    await settings.setFont(InterfaceFont.serif);
    final next = replaceHomeMetric(defaultHomeMetrics, 2, HomeMetric.wind);
    await settings.setMetrics(next);
    await settings.load();
    expect(settings.font, InterfaceFont.serif);
    expect(settings.metrics, next);
  });
}
