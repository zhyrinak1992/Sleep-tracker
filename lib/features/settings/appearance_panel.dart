import 'package:flutter/material.dart';
import '../../data/appearance_settings.dart';
import '../../data/home_health_metrics.dart';
import '../../data/sleep_database.dart';
import '../../theme/app_theme.dart';
import '../../widgets/section_card.dart';
import '../home/weather_route_backdrop.dart';

final _appearance = AppearanceSettings.instance;

void _open(BuildContext context, Widget page) {
  Navigator.of(context).push(WeatherImmediateRoute<void>(builder: (_) => page));
}

class AppearancePanel extends StatelessWidget {
  const AppearancePanel({super.key});
  @override
  Widget build(BuildContext context) => SectionCard(child: ListTile(
    contentPadding: EdgeInsets.zero,
    leading: const Icon(Icons.palette_outlined, color: AppTheme.chromeAccent),
    title: const Text('Оформление'),
    subtitle: const Text('Шрифты и верхняя панель'),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => _open(context, const _AppearanceScreen()),
  ));
}

class _AppearanceScreen extends StatelessWidget {
  const _AppearanceScreen();
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Оформление')),
    body: ListenableBuilder(listenable: _appearance, builder: (context, _) => ListView(
      padding: const EdgeInsets.all(20),
      children: [SectionCard(child: Column(children: [
        ListTile(leading: const Icon(Icons.text_fields, color: AppTheme.chromeAccent),
          title: const Text('Шрифты'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _open(context, const _FontScreen())),
        const Divider(),
        ListTile(leading: const Icon(Icons.dashboard_outlined, color: AppTheme.chromeAccent),
          title: const Text('Показатели'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _open(context, const _MetricsScreen())),
      ]))],
    )),
  );
}

class _FontScreen extends StatefulWidget {
  const _FontScreen();
  @override
  State<_FontScreen> createState() => _FontScreenState();
}

class _FontScreenState extends State<_FontScreen> {
  bool _busy = false;
  Future<void> _select(InterfaceFont font) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _appearance.setFont(font);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Не удалось сохранить шрифт.')));
    } finally { if (mounted) setState(() => _busy = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Шрифты')),
    body: ListenableBuilder(listenable: _appearance, builder: (context, _) => ListView(
      padding: const EdgeInsets.all(20),
      children: [SectionCard(child: Column(children: [
        for (final font in InterfaceFont.values) ...[
          if (font != InterfaceFont.values.first) const Divider(),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(vertical: 5, horizontal: 8),
            title: Text(font.label, style: TextStyle(fontFamily: font.family, fontWeight: FontWeight.w400)),
            subtitle: Padding(padding: const EdgeInsets.only(top: 5), child: Text('Последняя ночь · 7 ч 42 мин',
              style: TextStyle(fontFamily: font.headingFamily, fontSize: 17,
                fontWeight: font == InterfaceFont.serif ? FontWeight.w600 : FontWeight.w300, color: Colors.white))),
            trailing: _appearance.font == font ? const Icon(Icons.check, color: AppTheme.chromeAccent) : null,
            selected: _appearance.font == font,
            onTap: _busy ? null : () => _select(font),
          ),
        ],
      ]))],
    )),
  );
}

class _MetricsScreen extends StatefulWidget {
  const _MetricsScreen();
  @override
  State<_MetricsScreen> createState() => _MetricsScreenState();
}
class _MetricsScreenState extends State<_MetricsScreen> {
  bool _busy = false;
  Future<void> _save(Future<void> Function() work) async {
    if (_busy) return;
    setState(() => _busy = true);
    try { await work(); } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Не удалось сохранить оформление.')));
    } finally { if (mounted) setState(() => _busy = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Показатели')),
    body: ListenableBuilder(listenable: _appearance, builder: (context, _) => ListView(
      padding: const EdgeInsets.all(20), children: [
        SectionCard(child: Row(children: [
          for (final metric in _appearance.metrics) Expanded(child: Column(children: [
            Icon(metric.icon, color: AppTheme.chromeAccent),
            const SizedBox(height: 4), const Text('—'),
          ])),
        ])),
        const SizedBox(height: 16),
        SectionCard(child: Column(children: [
          for (var i = 0; i < _appearance.metrics.length; i++) ...[
            if (i > 0) const Divider(),
            ListTile(
              leading: Icon(_appearance.metrics[i].icon, color: AppTheme.chromeAccent),
              title: Text(_appearance.metrics[i].label),
              subtitle: Text('Место ${i + 1}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: _busy ? null : () => _open(context, _MetricPicker(index: i)),
            ),
          ],
        ])),
        const SizedBox(height: 12),
        const Text('Если показатель уже выбран, он поменяется местами с текущим. «—» означает отсутствие данных.', style: TextStyle(color: AppTheme.chromeMuted, fontSize: 12)),
        if (_appearance.metrics.any((m) => m == HomeMetric.steps || m == HomeMetric.restingPulse))
          OutlinedButton.icon(onPressed: _busy ? null : () => _save(() async {
            final ok = await HomeHealthMetrics.authorize(SleepDatabase.instance);
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok ? 'Запрос чтения завершён. Обновите верхнюю панель.' : 'Apple Health недоступен или разрешение не выдано.')));
          }), icon: const Icon(Icons.favorite_border), label: const Text('Разрешить чтение показателей Apple Health')),
        TextButton(onPressed: _busy ? null : () => _save(() => _appearance.setMetrics(defaultHomeMetrics)), child: const Text('Сбросить панель')),
      ],
    )),
  );
}

class _MetricPicker extends StatefulWidget {
  const _MetricPicker({required this.index});
  final int index;
  @override
  State<_MetricPicker> createState() => _MetricPickerState();
}
class _MetricPickerState extends State<_MetricPicker> {
  bool _busy = false;
  Future<void> _select(HomeMetric metric) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _appearance.setMetrics(replaceHomeMetric(_appearance.metrics, widget.index, metric));
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Не удалось сохранить показатель.')));
    } finally { if (mounted) setState(() => _busy = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('Место ${widget.index + 1}')),
    body: ListenableBuilder(listenable: _appearance, builder: (context, _) => ListView(
      padding: const EdgeInsets.all(20),
      children: [SectionCard(child: Column(children: [
        for (final metric in HomeMetric.values) ...[
          if (metric != HomeMetric.values.first) const Divider(),
          ListTile(
            leading: Icon(metric.icon, color: AppTheme.chromeAccent),
            title: Text(metric.label),
            selected: _appearance.metrics[widget.index] == metric,
            trailing: _appearance.metrics[widget.index] == metric ? const Icon(Icons.check, color: AppTheme.chromeAccent) : null,
            onTap: _busy ? null : () => _select(metric),
          ),
        ],
      ]))],
    )),
  );
}
