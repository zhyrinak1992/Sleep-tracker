import 'dart:io';
import 'package:health/health.dart';
import 'appearance_settings.dart';
import 'sleep_database.dart';

/// Explicit read-only permission request; no automatic permission prompts.
class HomeHealthMetrics {
  static final _health = Health();
  static const _types = [HealthDataType.STEPS, HealthDataType.RESTING_HEART_RATE];

  static Future<bool> authorize(SleepDatabase database) async {
    if (!Platform.isIOS) return false;
    await _health.configure();
    final ok = await _health.requestAuthorization(_types,
      permissions: List.filled(_types.length, HealthDataAccess.READ));
    if (ok) await database.setAppMetadata('home_health_read_requested', 'true');
    return ok;
  }

  static Future<Map<HomeMetric, String>> read(SleepDatabase database, List<HomeMetric> metrics) async {
    if (!Platform.isIOS || !metrics.any((m) => m == HomeMetric.steps || m == HomeMetric.restingPulse)) return const {};
    try {
      if (await database.getAppMetadata('apple_health_connected') != 'true' &&
          await database.getAppMetadata('home_health_read_requested') != 'true') return const {};
      await _health.configure();
      final now = DateTime.now();
      final start = DateTime(now.year, now.month, now.day);
      final result = <HomeMetric, String>{};
      if (metrics.contains(HomeMetric.steps)) {
        try {
          // A zero from an empty/denied HealthKit query is not evidence of zero steps.
          final samples = await _health.getHealthDataFromTypes(types: const [HealthDataType.STEPS], startTime: start, endTime: now);
          if (samples.isNotEmpty) {
            final int? steps = await _health.getTotalStepsInInterval(start, now);
            if (steps != null && steps >= 0) result[HomeMetric.steps] = '$steps';
          }
        } catch (_) { /* Missing permission or data. */ }
      }
      if (metrics.contains(HomeMetric.restingPulse)) {
        try {
          final samples = await _health.getHealthDataFromTypes(types: const [HealthDataType.RESTING_HEART_RATE], startTime: start, endTime: now);
          final valid = samples.where((point) => point.value is NumericHealthValue).toList()
            ..sort((a,b) => b.dateFrom.compareTo(a.dateFrom));
          for (final point in valid) {
            final value = (point.value as NumericHealthValue).numericValue;
            if (value.isFinite && value > 0) { result[HomeMetric.restingPulse] = '${value.round()} уд/мин'; break; }
          }
        } catch (_) { /* Do not substitute ordinary heart rate. */ }
      }
      return result;
    } catch (_) { return const {}; }
  }
}
