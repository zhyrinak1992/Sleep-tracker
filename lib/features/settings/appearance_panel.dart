import 'package:flutter/material.dart';
import '../../data/appearance_settings.dart';
import '../../data/home_health_metrics.dart';
import '../../data/sleep_database.dart';
import '../../theme/app_theme.dart';
import '../../widgets/section_card.dart';

class AppearancePanel extends StatefulWidget {
  const AppearancePanel({super.key});
  @override
  State<AppearancePanel> createState() => _AppearancePanelState();
}

class _AppearancePanelState extends State<AppearancePanel> {
  final _settings = AppearanceSettings.instance;
  bool _busy = false;
  Future<void> _save(Future<void> Function() work) async {
    if (_busy) return;
    setState(() => _busy = true);
    try { await work(); } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Не удалось сохранить оформление.')));
    } finally { if (mounted) setState(() => _busy = false); }
  }
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _settings,
    builder: (context, _) => SectionCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Оформление', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 12),
      const Text('Шрифт интерфейса'),
      const SizedBox(height: 6),
      for (final font in InterfaceFont.values)
        Padding(padding: const EdgeInsets.only(bottom: 6), child: OutlinedButton(
          onPressed: _busy ? null : () => _save(() => _settings.setFont(font)),
          child: Row(children: [
            Icon(_settings.font == font ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: AppTheme.teal),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(font.label, style: TextStyle(fontFamily: font.family, fontWeight: FontWeight.w400)),
              Text('Последняя ночь · 7 ч 42 мин', style: TextStyle(fontFamily: font.headingFamily, fontSize: 17,
                fontWeight: font == InterfaceFont.notoLight ? FontWeight.w300 : FontWeight.w600, color: Colors.white)),
            ])),
          ]),
        )),
      const SizedBox(height: 16),
      Text('Верхняя панель', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20), color: AppTheme.surfaceLight.withValues(alpha: .5),
        border: Border.all(color: AppTheme.border.withValues(alpha: .4))),
        child: Row(children: [for (final metric in _settings.metrics) Expanded(child: Column(children: [
          Icon(metric.icon, color: AppTheme.teal),
          const SizedBox(height: 4),
          const Text('—'),
        ]))])),
      const SizedBox(height: 8),
      for (var i = 0; i < _settings.metrics.length; i++)
        Padding(padding: const EdgeInsets.only(bottom: 8), child: DropdownButtonFormField<HomeMetric>(
          key: ValueKey('home-metric-$i-${_settings.metrics[i].name}'),
          initialValue: _settings.metrics[i], isExpanded: true,
          decoration: InputDecoration(labelText: 'Место ${i + 1}'),
          items: HomeMetric.values.map((metric) => DropdownMenuItem(value: metric, child: Row(children: [
            Icon(metric.icon, size: 18, color: AppTheme.teal), const SizedBox(width: 7),
            Expanded(child: Text(metric.label, overflow: TextOverflow.ellipsis)),
          ]))).toList(),
          onChanged: _busy ? null : (next) {
            if (next != null) _save(() => _settings.setMetrics(replaceHomeMetric(_settings.metrics, i, next)));
          },
        )),
      const Text('Если показатель уже выбран, он поменяется местами с текущим. Доступны только реальные данные; «—» означает отсутствие показаний.', style: TextStyle(color: AppTheme.muted, fontSize: 12)),
      if (_settings.metrics.any((m) => m == HomeMetric.steps || m == HomeMetric.restingPulse))
        OutlinedButton.icon(onPressed: _busy ? null : () => _save(() async {
          final ok = await HomeHealthMetrics.authorize(SleepDatabase.instance);
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok ? 'Запрос чтения завершён. Обновите верхнюю панель.' : 'Apple Health недоступен или разрешение не выдано.')));
        }), icon: const Icon(Icons.favorite_border), label: const Text('Разрешить чтение показателей Apple Health')),
      TextButton(onPressed: _busy ? null : () => _save(() => _settings.setMetrics(defaultHomeMetrics)), child: const Text('Сбросить панель')),
    ])),
  );
}
