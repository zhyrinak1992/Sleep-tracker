import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';
import '../../data/weather_service.dart';
import 'weather_atmosphere.dart';
import 'dart:math' as math;

import '../../data/sleep_database.dart';
import '../../data/yandex_smart_home_service.dart';
import '../analysis/moon_phase_analytics.dart';

class HomeEnvironmentCard extends StatefulWidget {
  const HomeEnvironmentCard({super.key, required this.database, this.onWeatherChanged});
  final SleepDatabase database;
  final ValueChanged<WeatherAtmosphere>? onWeatherChanged;

  @override
  State<HomeEnvironmentCard> createState() => _HomeEnvironmentCardState();
}

class _HomeEnvironmentCardState extends State<HomeEnvironmentCard> with WidgetsBindingObserver {
  Timer? _weatherTimer;
  bool _weatherBusy = false;
  bool _foreground = true;
  double? _outsideTemperature;
  double? _roomTemperature;
  double? _roomHumidity;
  String? _roomName;
  String _weatherStatus = 'Определяем местоположение…';
  String _roomStatus = 'Проверяем датчик Яндекса…';
  DateTime? _weatherUpdated;
  DateTime? _roomUpdated;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _startWeatherTimer();
  }

  void _startWeatherTimer() {
    _weatherTimer?.cancel();
    if (_foreground) {
      _weatherTimer = Timer.periodic(const Duration(minutes: 15), (_) => _loadWeather());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _startWeatherTimer();
    if (_foreground) _loadWeather();
  }

  @override
  void dispose() {
    _weatherTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() { _loading = true; });
    await Future.wait([_loadWeather(), _loadYandex()]);
    if (mounted) setState(() { _loading = false; });
  }

  Future<void> _loadWeather() async {
    if (_weatherBusy || !_foreground) return;
    _weatherBusy = true;
    try {
      final selected = await WeatherService.instance.loadSelectedLocation(database: widget.database);
      double latitude, longitude;
      String source;
      if (selected != null) {
        latitude = selected.latitude;
        longitude = selected.longitude;
        source = selected.label;
      } else {
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever ||
            !await Geolocator.isLocationServiceEnabled()) {
          if (mounted) {
            setState(() {
              _outsideTemperature = null;
              _weatherUpdated = null;
              _weatherStatus = 'Выберите город или разрешите геолокацию iPhone';
            });
            widget.onWeatherChanged?.call(WeatherAtmosphere.unknown);
          }
          return;
        }
        final position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 15)),
        );
        latitude = position.latitude;
        longitude = position.longitude;
        source = 'По геолокации iPhone';
      }
      final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': latitude.toStringAsFixed(5),
        'longitude': longitude.toStringAsFixed(5),
        'current': 'temperature_2m,weather_code',
        'temperature_unit': 'celsius',
        'timezone': 'UTC',
      });
      final response = await http.get(uri).timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) throw Exception('HTTP ${response.statusCode}');
      final decoded = jsonDecode(response.body);
      final current = decoded is Map ? decoded['current'] : null;
      final value = current is Map ? current['temperature_2m'] : null;
      final code = current is Map ? current['weather_code'] : null;
      final rawTime = current is Map ? current['time'] : null;
      final measured = rawTime is String ? DateTime.tryParse(rawTime.endsWith('Z') ? rawTime : '${rawTime}Z') : null;
      final fresh = measured != null && DateTime.now().toUtc().difference(measured).abs() <= const Duration(hours: 2);
      if (!fresh) throw const FormatException('Нет свежих погодных данных');
      if (mounted) {
        setState(() {
          _outsideTemperature = value is num && value.toDouble().isFinite ? value.toDouble() : null;
          _weatherUpdated = measured!.toLocal();
          _weatherStatus = '$source · Open-Meteo';
        });
        widget.onWeatherChanged?.call(weatherAtmosphereForCode(code));
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _outsideTemperature = null;
          _weatherUpdated = null;
          _weatherStatus = 'Погодные данные недоступны';
        });
        widget.onWeatherChanged?.call(WeatherAtmosphere.unknown);
      }
    } finally {
      _weatherBusy = false;
    }
  }

  Future<void> _loadYandex() async {
    try {
      final service = YandexSmartHomeService.instance;
      if (!await service.isConnected) {
        if (mounted) setState(() => _roomStatus = 'Яндекс не подключён');
        return;
      }
      final deviceId = await widget.database.getAppMetadata('yandex_selected_device_id');
      if (deviceId == null || deviceId.isEmpty) {
        if (mounted) setState(() => _roomStatus = 'Выберите датчик в настройках');
        return;
      }
      try {
        await service.refreshSelectedDevice(
          deviceId: deviceId,
          sessionId: (await widget.database.getOpenSession())?.id,
        );
      } catch (_) {
        // Keep showing the last real sample if the sensor is temporarily offline.
      }
      final rows = await widget.database.getClimateSamples(deviceId: deviceId);
      final temperature = rows.where((row) => row['metric_type'] == 'temperature').toList();
      final humidity = rows.where((row) => row['metric_type'] == 'humidity').toList();
      final latestRows = [...temperature, ...humidity];
      latestRows.sort((a, b) => DateTime.parse(b['measured_at'] as String)
          .compareTo(DateTime.parse(a['measured_at'] as String)));
      if (mounted) setState(() {
        if (temperature.isNotEmpty) {
          final row = temperature.last;
          _roomTemperature = (row['value'] as num).toDouble();
          _roomName = row['room_name'] as String? ?? row['device_name'] as String?;
        }
        if (humidity.isNotEmpty) _roomHumidity = (humidity.last['value'] as num).toDouble();
        _roomUpdated = latestRows.isEmpty ? null : DateTime.parse(latestRows.first['measured_at'] as String).toLocal();
        _roomStatus = latestRows.isEmpty ? 'Нет сохранённых показаний датчика' : 'Данные датчика Яндекса';
      });
    } catch (_) {
      if (mounted) setState(() => _roomStatus = 'Показания Яндекса недоступны');
    }
  }

  String _updated(DateTime? value) => value == null
      ? 'Нет времени измерения'
      : 'Обновлено в ${TimeOfDay.fromDateTime(value).format(context)}';

  @override
  Widget build(BuildContext context) {
    final moon = MoonPhaseAnalytics.at(DateTime.now());
    final roomDetails = [
      _roomStatus,
      if (_roomName != null && _roomName!.isNotEmpty) _roomName!,
      if (_roomUpdated != null) _updated(_roomUpdated),
    ].join(' · ');
    return HomeEnvironmentStrip(
      phaseIndex: MoonPhaseAnalytics.labels.indexOf(moon.label),
      outsideTemperature: _outsideTemperature,
      roomTemperature: _roomTemperature,
      roomHumidity: _roomHumidity,
      weatherDetails: _weatherStatus + (_weatherUpdated == null ? '' : ' · ${_updated(_weatherUpdated)}'),
      roomDetails: roomDetails,
      onRefresh: _loading ? null : _load,
    );
  }
}

/// A single row of four equally sized readings, independently testable
/// without location, network or smart-home platform services.
class HomeEnvironmentStrip extends StatelessWidget {
  const HomeEnvironmentStrip({
    super.key,
    required this.phaseIndex,
    this.outsideTemperature,
    this.roomTemperature,
    this.roomHumidity,
    this.weatherDetails = '',
    this.roomDetails = '',
    this.onRefresh,
  });

  final int phaseIndex;
  final double? outsideTemperature;
  final double? roomTemperature;
  final double? roomHumidity;
  final String weatherDetails;
  final String roomDetails;
  final VoidCallback? onRefresh;

  static const shortPhases = [
    'Новолуние', 'Раст. серп', '1-я четв.', 'Растущая',
    'Полнолуние', 'Убывающая', '3-я четв.', 'Убыв. серп',
  ];

  String _temperature(double? value) =>
      value == null || !value.isFinite ? '—' : '${value.toStringAsFixed(1)}°C';

  String _humidity(double? value) =>
      value == null || !value.isFinite ? '—' : '${value.toStringAsFixed(0)}%';

  @override
  Widget build(BuildContext context) {
    final index = phaseIndex.clamp(0, 7).toInt();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: const Color(0x80211B43),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0x559F80C8)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onRefresh,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
            child: Row(
              key: const ValueKey('environment-strip-row'),
              children: [
                _EnvironmentReading(
                  label: 'Лунная фаза',
                  value: shortPhases[index],
                  description: MoonPhaseAnalytics.labels[index],
                  icon: CustomPaint(
                    key: ValueKey('moon-phase-$index'),
                    size: const Size.square(24),
                    painter: _MoonPhaseIconPainter(index),
                  ),
                ),
                _EnvironmentReading(
                  label: 'Температура на улице',
                  value: _temperature(outsideTemperature),
                  description: weatherDetails,
                  icon: const Icon(Icons.thermostat_outlined, size: 23),
                ),
                _EnvironmentReading(
                  label: 'Влажность в комнате',
                  value: _humidity(roomHumidity),
                  description: roomDetails,
                  icon: const Icon(Icons.water_drop_outlined, size: 23),
                ),
                _EnvironmentReading(
                  label: 'Температура в комнате',
                  value: _temperature(roomTemperature),
                  description: roomDetails,
                  icon: const Icon(Icons.home_outlined, size: 23),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EnvironmentReading extends StatelessWidget {
  const _EnvironmentReading({
    required this.label,
    required this.value,
    required this.description,
    required this.icon,
  });
  final String label;
  final String value;
  final String description;
  final Widget icon;

  @override
  Widget build(BuildContext context) {
    final detail = [label, value, if (description.isNotEmpty) description].join(' · ');
    return Expanded(
      child: Tooltip(
        message: detail,
        excludeFromSemantics: true,
        child: Semantics(
          label: detail,
          excludeSemantics: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconTheme(
                  data: const IconThemeData(color: Color(0xFFE8C7F6)),
                  child: icon,
                ),
                const SizedBox(height: 5),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value,
                    maxLines: 1,
                    softWrap: false,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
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
