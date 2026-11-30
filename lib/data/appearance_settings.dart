import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum InterfaceFont {
  notoLight('Noto Sans Light', 'NotoUi', 'NotoUi'),
  interLight('Inter Light', 'InterUi', 'InterUi'),
  serif('Noto Serif + Inter', 'InterUi', 'NotoSerifUi');

  const InterfaceFont(this.label, this.family, this.headingFamily);
  final String label, family, headingFamily;
}

enum HomeMetric {
  moon('Фаза Луны', Icons.nights_stay_outlined),
  temperature('Температура на улице', Icons.thermostat_outlined),
  humidity('Влажность на улице', Icons.water_drop_outlined),
  weather('Погода', Icons.cloud_outlined),
  sunrise('Рассвет', Icons.wb_twilight),
  sunset('Закат', Icons.wb_sunny_outlined),
  pressure('Атмосферное давление', Icons.speed_outlined),
  wind('Ветер', Icons.air),
  restingPulse('Пульс покоя', Icons.favorite_border),
  steps('Шаги', Icons.directions_walk),
  alarm('Будильник', Icons.alarm_outlined);

  const HomeMetric(this.label, this.icon);
  final String label;
  final IconData icon;
}

const defaultHomeMetrics = [HomeMetric.moon, HomeMetric.temperature, HomeMetric.sunrise, HomeMetric.sunset];

List<HomeMetric> parseHomeMetrics(List<String>? names) {
  if (names == null || names.length != 4 || names.toSet().length != 4) return defaultHomeMetrics;
  final parsed = names.map((name) => HomeMetric.values.where((v) => v.name == name).firstOrNull).toList();
  if (parsed.any((v) => v == null)) return defaultHomeMetrics;
  return List.unmodifiable(parsed.cast<HomeMetric>());
}

List<HomeMetric> replaceHomeMetric(List<HomeMetric> previous, int index, HomeMetric next) {
  final values = [...previous];
  final existing = values.indexOf(next);
  if (existing >= 0) values[existing] = values[index];
  values[index] = next;
  return List.unmodifiable(values);
}

class AppearanceSettings extends ChangeNotifier {
  AppearanceSettings._();
  static final instance = AppearanceSettings._();
  InterfaceFont _font = InterfaceFont.notoLight;
  List<HomeMetric> _metrics = defaultHomeMetrics;
  InterfaceFont get font => _font;
  List<HomeMetric> get metrics => _metrics;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _font = InterfaceFont.values.where((v) => v.name == prefs.getString('appearance_font_v1')).firstOrNull ?? InterfaceFont.notoLight;
    _metrics = parseHomeMetrics(prefs.getStringList('appearance_home_metrics_v1'));
    notifyListeners();
  }

  Future<void> setFont(InterfaceFont font) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString('appearance_font_v1', font.name)) throw StateError('Не удалось сохранить шрифт.');
    _font = font;
    notifyListeners();
  }

  Future<void> setMetrics(List<HomeMetric> metrics) async {
    final next = parseHomeMetrics(metrics.map((v) => v.name).toList());
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setStringList('appearance_home_metrics_v1', next.map((v) => v.name).toList())) throw StateError('Не удалось сохранить панель.');
    _metrics = next;
    notifyListeners();
  }
}
