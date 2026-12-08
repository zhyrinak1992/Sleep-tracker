import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import '../../data/appearance_settings.dart';
import '../../data/home_health_metrics.dart';
import '../../data/weather_service.dart';
import '../../data/sleep_database.dart';
import '../analysis/moon_phase_analytics.dart';
import 'weather_atmosphere.dart';
import '../../theme/weather_glass_palette.dart';

class HomeEnvironmentCard extends StatefulWidget {
  const HomeEnvironmentCard({super.key, required this.database, this.onWeatherChanged});
  final SleepDatabase database;
  final ValueChanged<HomeSky>? onWeatherChanged;
  @override
  State<HomeEnvironmentCard> createState() => _HomeEnvironmentCardState();
}

class _HomeEnvironmentCardState extends State<HomeEnvironmentCard> with WidgetsBindingObserver {
  final _appearance = AppearanceSettings.instance;
  Timer? _timer;
  bool _busy = false, _foreground = true, _hasWeatherResult=false;
  Map<HomeMetric, String> _weatherValues = const {}, _healthValues = const {};
  String _weatherStatus = 'Определяем местоположение…';
  String _healthStatus = 'Apple Health: нет доступных данных за сегодня';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _appearance.addListener(_selectionChanged);
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
    _load();
    _startTimer();
  }

  void _selectionChanged() { if (mounted) setState(() {}); _loadHealth(); }
  void _startTimer() {
    _timer?.cancel();
    if (_foreground) _timer = Timer.periodic(const Duration(minutes: 5), (_) => _load());
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _startTimer();
    if (_foreground) _load();
  }
  @override
  void dispose() {
    _timer?.cancel();
    _appearance.removeListener(_selectionChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  Future<void> _load() async {
    if (_busy || !_foreground) return;
    if (mounted) setState(() => _busy = true);
    try { await Future.wait([_loadWeather(), _loadHealth()]); }
    finally { if (mounted) setState(() => _busy = false); }
  }
  Future<void> _loadHealth() async {
    if (!_foreground) return;
    final result = await HomeHealthMetrics.read(widget.database, _appearance.metrics);
    if (!mounted) return;
    setState(() {
      _healthValues = result;
      _healthStatus = 'Apple Health · сегодня · последнее обновление ${TimeOfDay.now().format(context)}';
    });
  }

  void _noWeather(String reason) {
    if (!mounted) return;
    setState(() { _weatherValues = const {}; _weatherStatus = reason; });
    // A transient network failure should not replace a real landscape with
    // an approximate one. Only the initial failed request chooses fallback.
    if(!_hasWeatherResult) {
      _hasWeatherResult=true;
      widget.onWeatherChanged?.call(HomeSky.fallback(DateTime.now()));
    }
  }

  Future<void> _loadWeather() async {
    try {
      final selected = await WeatherService.instance.loadSelectedLocation(database: widget.database);
      double latitude, longitude;
      String source;
      if (selected != null) {
        latitude = selected.latitude; longitude = selected.longitude; source = selected.label;
      } else {
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever ||
            !await Geolocator.isLocationServiceEnabled()) {
          _noWeather('Выберите город или разрешите геолокацию iPhone');
          return;
        }
        final position = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 8)));
        latitude = position.latitude; longitude = position.longitude; source = 'По геолокации iPhone';
      }
      final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': latitude.toStringAsFixed(5), 'longitude': longitude.toStringAsFixed(5),
        'current': 'temperature_2m,relative_humidity_2m,weather_code,is_day,pressure_msl,wind_speed_10m,wind_direction_10m,wind_gusts_10m',
        'daily': 'sunrise,sunset', 'forecast_days': '1',
        'temperature_unit': 'celsius', 'wind_speed_unit': 'ms',
        'timezone': 'auto', 'timeformat': 'unixtime',
      });
      final response = await http.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) throw const FormatException('Погода недоступна');
      final decoded = jsonDecode(response.body);
      if (decoded is! Map || decoded['current'] is! Map) throw const FormatException('Нет текущей погоды');
      final current = decoded['current'] as Map;
      final measured = epochWeatherTime(current['time']);
      final now = DateTime.now();
      if (measured == null || now.toUtc().difference(measured).abs() > const Duration(hours: 2)) {
        throw const FormatException('Нет свежих погодных данных');
      }
      final daily = decoded['daily'];
      DateTime? solar(String key) {
        final series = daily is Map ? daily[key] : null;
        return series is List && series.isNotEmpty ? epochWeatherTime(series.first) : null;
      }
      final rise = solar('sunrise'), set = solar('sunset');
      final offset = decoded['utc_offset_seconds'];
      String? localTime(DateTime? time) {
        if (time == null || offset is! num || !offset.isFinite) return null;
        final local = time.add(Duration(seconds: offset.toInt()));
        return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
      }
      String? number(String key, String unit, int digits, {double multiplier = 1}) {
        final raw = current[key];
        if (raw is! num || !raw.isFinite) return null;
        return '${(raw * multiplier).toStringAsFixed(digits)}$unit';
      }
      final weather = weatherAtmosphereForCode(current['weather_code']);
      final wind = current['wind_speed_10m'];
      final sky = HomeSky(weather: weather, phase: homeDayPhase(now, sunrise: rise, sunset: set,
        isDay: current['is_day'] == 1 ? true : current['is_day'] == 0 ? false : null),
        windy: wind is num && wind.isFinite && wind >= 5,
        snowMotion:weather==WeatherAtmosphere.snow?SnowMotion.fromWeather(
          code:current['weather_code'],wind:wind,direction:current['wind_direction_10m'],
          gusts:current['wind_gusts_10m']):const SnowMotion());
      if (!mounted) return;
      final vals = <HomeMetric, String?>{
        HomeMetric.temperature: number('temperature_2m', '°C', 1),
        HomeMetric.humidity: number('relative_humidity_2m', '%', 0),
        HomeMetric.pressure: number('pressure_msl', ' мм', 0, multiplier: .750061683),
        HomeMetric.wind: number('wind_speed_10m', ' м/с', 1),
        HomeMetric.weather: weather == WeatherAtmosphere.unknown ? null : weatherLabel(weather),
        HomeMetric.sunrise: localTime(rise), HomeMetric.sunset: localTime(set),
      };
      setState(() {
        _weatherValues = {for (final entry in vals.entries) if (entry.value != null) entry.key: entry.value!};
        _weatherStatus = '$source · Open-Meteo · ${localTime(measured) ?? 'время UTC'} (местное время)';
      });
      _hasWeatherResult=true;
      widget.onWeatherChanged?.call(sky);
    } catch (_) { _noWeather('Погодные данные недоступны'); }
  }

  @override
  Widget build(BuildContext context) {
    final moon = MoonPhaseAnalytics.at(DateTime.now());
    return HomeEnvironmentStrip(
      phaseIndex: MoonPhaseAnalytics.labels.indexOf(moon.label),
      metrics: _appearance.metrics,
      values: {..._weatherValues, ..._healthValues},
      weatherDetails: _weatherStatus,
      healthDetails: _healthStatus,
      onRefresh: _busy ? null : _load,
    );
  }
}

class HomeEnvironmentStrip extends StatelessWidget {
  const HomeEnvironmentStrip({super.key, required this.phaseIndex, this.metrics = defaultHomeMetrics,
    this.values = const {}, this.weatherDetails = '', this.healthDetails = '', this.onRefresh});
  final int phaseIndex;
  final List<HomeMetric> metrics;
  final Map<HomeMetric, String> values;
  final String weatherDetails, healthDetails;
  final VoidCallback? onRefresh;

  static const shortPhases = [
    'Новолуние', 'Раст. серп', '1-я четв.', 'Растущая',
    'Полнолуние', 'Убывающая', '3-я четв.', 'Убыв. серп',
  ];

  @override
  Widget build(BuildContext context) {
    final palette = WeatherGlassPalette.of(context);
    final index = phaseIndex.clamp(0, 7).toInt();
    String description(HomeMetric metric) => switch (metric) {
      HomeMetric.moon => MoonPhaseAnalytics.labels[index],
      HomeMetric.steps || HomeMetric.restingPulse => healthDetails,
      HomeMetric.alarm => 'Системные будильники iOS недоступны для чтения. Будильник не создан.',
      _ => weatherDetails,
    };
    return Padding(padding: const EdgeInsets.only(bottom: 12), child: Material(
      color: palette.solid.withValues(alpha: .76),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: palette.border)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onRefresh, child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        child: Row(key: const ValueKey('environment-strip-row'), children: [
          for (final metric in metrics) _EnvironmentReading(
            label: metric.label,
            value: metric == HomeMetric.moon ? shortPhases[index] : values[metric] ?? '—',
            description: description(metric),
            icon: metric == HomeMetric.moon
              ? CustomPaint(key: ValueKey('moon-phase-$index'), size: const Size.square(24), painter: _MoonPhaseIconPainter(index))
              : Icon(metric.icon, size: 23),
          ),
        ]),
      )),
    ));
  }
}

class _EnvironmentReading extends StatelessWidget {
  const _EnvironmentReading({required this.label, required this.value, required this.description, required this.icon});
  final String label, value, description;
  final Widget icon;
  @override
  Widget build(BuildContext context) {
    final detail = [label, value, if (description.isNotEmpty) description].join(' · ');
    return Expanded(child: Tooltip(message: detail, excludeFromSemantics: true,
      child: Semantics(label: detail, excludeSemantics: true,
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: Column(
          mainAxisSize: MainAxisSize.min, children: [
            IconTheme(data: IconThemeData(color: WeatherGlassPalette.of(context).accent), child: icon),
            const SizedBox(height: 5),
            FittedBox(fit: BoxFit.scaleDown, child: Text(value, maxLines: 1, softWrap: false,
              style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600))),
          ],
        )),
      ),
    ));
  }
}

/// Draws all eight discrete phases, with the illuminated side changing
/// between waxing and waning; no dependency on the system emoji font.
class _MoonPhaseIconPainter extends CustomPainter {
  const _MoonPhaseIconPainter(this.index);
  final int index;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 1.5;
    final disk = Paint()..color = const Color(0xFF554B73);
    final lit = Paint()..color = const Color(0xFFFFD8A8);
    canvas.drawCircle(center, radius, disk);
    if (index == 4) {
      canvas.drawCircle(center, radius, lit);
    } else if (index != 0) {
      final angle = index * math.pi / 4;
      final side = index < 4 ? 1.0 : -1.0;
      final path = Path()..moveTo(center.dx, center.dy - radius);
      for (var i = 0; i <= 32; i++) {
        final y = -radius + 2 * radius * i / 32;
        final x = math.sqrt(math.max(0.0, radius * radius - y * y));
        path.lineTo(center.dx + side * math.cos(angle) * x, center.dy + y);
      }
      for (var i = 32; i >= 0; i--) {
        final y = -radius + 2 * radius * i / 32;
        final x = math.sqrt(math.max(0.0, radius * radius - y * y));
        path.lineTo(center.dx + side * x, center.dy + y);
      }
      path.close();
      canvas.drawPath(path, lit);
    }
    canvas.drawCircle(center, radius, Paint()
      ..color = const Color(0xAAFFD8A8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7);
  }

  @override
  bool shouldRepaint(covariant _MoonPhaseIconPainter oldDelegate) =>
      index != oldDelegate.index;
}
