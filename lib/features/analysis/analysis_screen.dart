import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../data/sleep_database.dart';
import '../../models/sleep_session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/section_card.dart';
import '../../theme/weather_glass_palette.dart';
import 'analysis_navigation.dart';
import 'sleep_analytics.dart';
import 'morning_tags_summary_card.dart';
import 'individual_sleep_need_card.dart';
import 'weekday_comparison_screen.dart';
import 'moon_phase_screen.dart';
import 'climate_analytics.dart';
import 'climate_trend_chart.dart';
import 'daytime_sleep_card.dart';
import 'activity_summary_card.dart';
import 'activity_analysis_card.dart';
import 'weather_analysis_card.dart';
import 'sleep_period_comparison_screen.dart';
import 'tag_sleep_comparison_card.dart';
import 'tag_sleep_trends_screen.dart';
import 'sleep_regularity_analysis.dart';
import 'audio_event_analysis_card.dart';
import 'screen_time_analysis_card.dart';
import 'periodic_report_service.dart';
import 'periodic_reports_screen.dart';
import '../health/health_day_tag_monthly_report.dart';
import '../health/health_day_tag_monthly_reports_screen.dart';
import 'sleep_dynamics_screen.dart';
import 'sleep_forecast_screen.dart';
import '../home/comparison_suggestion_history_screen.dart';
import '../diary/sleep_session_detail_screen.dart';

class AnalysisScreen extends StatefulWidget {
  const AnalysisScreen({super.key, required this.database});
  final SleepDatabase database;

  @override
  State<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends State<AnalysisScreen> {
  late Future<List<SleepSession>> _future;
  late Future<Map<String, Map<String, Object?>>> _morningReports;
  bool? _wasActive;
  AnalysisPeriod _period = AnalysisPeriod.week;
  DateTime _anchor = DateTime.now();

  @override
  void initState() {
    super.initState();
    _loadSessions();
    unawaited(_generateClosedReports());
  }

  void _loadSessions() {
    _future = widget.database.getSessions(limit: null);
    _morningReports = _future.then((sessions) =>
      widget.database.getMorningReportsForSessions(sessions.map((s) => s.id).toList()));
    // Keep an early error from escaping before the summary is mounted.
    _morningReports.ignore();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active = TickerMode.of(context);
    if (active && _wasActive == false) _loadSessions();
    _wasActive = active;
  }

  void _reload() {
    setState(_loadSessions);
    unawaited(_generateClosedReports());
  }

  Future<void> _generateClosedReports() async {
    try {
      await PeriodicReportService(widget.database).generateClosedReports();
    } catch (_) {
      // Periodic report generation must not block the primary analysis screen.
    }
    try {
      await HealthDayTagMonthlyReportService(widget.database).generateClosedReports();
    } catch (_) {
      // Health tag reports must not block the primary analysis screen.
    }
  }

  void _shift(int direction) {
    final start = SleepAnalytics.periodStart(_anchor, _period);
    setState(() => _anchor = direction < 0
        ? SleepAnalytics.previousPeriodStart(start, _period)
        : SleepAnalytics.nextPeriodStart(start, _period));
  }

  DateTime _bucketStart(DateTime periodStart, int index) {
    if (_period == AnalysisPeriod.week) return SleepAnalytics.addCalendarDays(periodStart, index);
    if (_period == AnalysisPeriod.month) {
      return DateTime(periodStart.year, periodStart.month, index * 7 + 1);
    }
    return DateTime(periodStart.year, index + 1);
  }

  DateTime _bucketEnd(DateTime periodStart, int index) {
    if (_period == AnalysisPeriod.week) return SleepAnalytics.addCalendarDays(periodStart, index + 1);
    if (_period == AnalysisPeriod.year) return DateTime(periodStart.year, index + 2);
    final next = DateTime(periodStart.year, periodStart.month, (index + 1) * 7 + 1);
    final monthEnd = DateTime(periodStart.year, periodStart.month + 1);
    return next.isBefore(monthEnd) ? next : monthEnd;
  }

  Future<void> _showChartDetails(
    BuildContext context,
    List<SleepSession> all,
    DateTime currentPeriodStart,
    DateTime previousPeriodStart,
    int index,
  ) async {
    List<SleepSession> bucket(DateTime periodStart) {
      final from = _bucketStart(periodStart, index);
      final to = _bucketEnd(periodStart, index);
      return all.where((session) =>
        !session.startedAt.isBefore(from) && session.startedAt.isBefore(to) &&
        session.duration != null && session.duration!.inMinutes > 0).toList()
        ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
    }

    final currentSessions = bucket(currentPeriodStart);
    final previousSessions = bucket(previousPeriodStart);
    double? average(List<SleepSession> sessions) => sessions.isEmpty ? null :
      sessions.fold<int>(0, (sum, item) => sum + item.duration!.inMinutes) / sessions.length;
    String averageLabel(List<SleepSession> sessions) {
      final value = average(sessions);
      return value == null ? 'Нет данных' : _duration(value);
    }
    String bucketTitle(DateTime start, DateTime end) =>
      '${DateFormat('d MMM', 'ru').format(start)} — ${DateFormat('d MMM', 'ru').format(SleepAnalytics.addCalendarDays(end, -1))}';

    Widget sessionList(List<SleepSession> sessions) {
      if (sessions.isEmpty) return const Text('Нет завершённых записей', style: TextStyle(color: AppTheme.chromeMuted));
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: sessions.map((session) =>
        Padding(padding: const EdgeInsets.only(top: 8), child: Row(children: [
          SizedBox(width: 48, child: Text(DateFormat('HH:mm').format(session.startedAt), style: const TextStyle(fontWeight: FontWeight.w600))),
          Expanded(child: Text(_duration(session.duration!.inMinutes.toDouble()))),
          if (session.morningRating != null) Text('Оценка ${session.morningRating}/5', style: const TextStyle(color: AppTheme.chromeMuted, fontSize: 12)),
        ]))).toList());
    }

    final currentFrom = _bucketStart(currentPeriodStart, index);
    final currentTo = _bucketEnd(currentPeriodStart, index);
    final previousFrom = _bucketStart(previousPeriodStart, index);
    final previousTo = _bucketEnd(previousPeriodStart, index);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_period == AnalysisPeriod.week
          ? DateFormat('EEEE, d MMMM', 'ru').format(currentFrom)
          : _period == AnalysisPeriod.month
              ? 'Неделя ${index + 1} месяца'
              : DateFormat('LLLL yyyy', 'ru').format(currentFrom)),
        content: SingleChildScrollView(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Текущий период · ${bucketTitle(currentFrom, currentTo)}', style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 5),
            Text('Средняя длительность: ${averageLabel(currentSessions)}'),
            Text('Завершённых ночей: ${currentSessions.length}'),
            sessionList(currentSessions),
            const Divider(height: 24),
            Text('Предыдущий период · ${bucketTitle(previousFrom, previousTo)}', style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 5),
            Text('Средняя длительность: ${averageLabel(previousSessions)}'),
            Text('Завершённых ночей: ${previousSessions.length}'),
            sessionList(previousSessions),
          ],
        )),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Закрыть'))],
      ),
    );
  }

  String _periodTitle(DateTime start) {
    if (_period == AnalysisPeriod.week) {
      final end = SleepAnalytics.addCalendarDays(start, 6);
      return '${DateFormat('d MMM', 'ru').format(start)} — ${DateFormat('d MMM', 'ru').format(end)}';
    }
    if (_period == AnalysisPeriod.year) return start.year.toString();
    return DateFormat('LLLL yyyy', 'ru').format(start);
  }

  Future<void> _openSection(BuildContext context, AnalysisMenuItem item) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder:item.builder));
    if(mounted) setState(_loadSessions);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<SleepSession>>(
    future: _future,
    builder: (context, snapshot) {
      final all = snapshot.data ?? const <SleepSession>[];
      final start = SleepAnalytics.periodStart(_anchor, _period);
      final current = SleepAnalytics.summarize(all, start, _period);
      final previousStart = SleepAnalytics.previousPeriodStart(start, _period);
      final previous = SleepAnalytics.summarize(all, previousStart, _period);
      final chart = SleepAnalytics.chartValues(current, _period);
      final periodLabel=_periodTitle(start);
      final database=widget.database;
      final reports=_morningReports;
      final end=SleepAnalytics.nextPeriodStart(start,_period);
      final palette=WeatherGlassPalette.of(context);

      AnalysisMenuItem detail(String title,String subtitle,IconData icon,WidgetBuilder body) =>
        AnalysisMenuItem(title:title,subtitle:subtitle,icon:icon,
          builder:(ctx)=>AnalysisDetailPage(title:title,periodLabel:periodLabel,
            children:[body(ctx)]));
      AnalysisMenuItem group(String title,String subtitle,IconData icon,List<AnalysisMenuItem> entries) =>
        AnalysisMenuItem(title:title,subtitle:subtitle,icon:icon,
          builder:(_)=>AnalysisDetailPage(title:title,periodLabel:periodLabel,
            children:[AnalysisSectionMenu(items:entries)]));
      AnalysisMenuItem link(String title,String subtitle,IconData icon,WidgetBuilder builder) =>
        AnalysisMenuItem(title:title,subtitle:subtitle,icon:icon,builder:builder);

      final comparison=detail('Сравнение с предыдущим периодом','Длительность, оценки и число ночей',
        Icons.compare_arrows_rounded,(_)=>Column(children:[
          _MetricCard(title:'Средняя длительность',value:_duration(current.averageDurationMinutes),
            detail:'${current.completed} завершённых ${_nightWord(current.completed)}',
            currentValue:current.averageDurationMinutes,previousValue:previous.averageDurationMinutes,unit:'мин'),
          const SizedBox(height:10),
          _MetricCard(title:'Средняя оценка самочувствия',
            value:current.averageRating==null?'Нет оценок':'${current.averageRating!.toStringAsFixed(1)} из 5',
            detail:'${current.rated} ${_ratingWord(current.rated)}',
            currentValue:current.averageRating,previousValue:previous.averageRating,unit:'балл'),
          const SizedBox(height:10),
          SectionCard(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            _ComparisonRow(label:'Завершённые ночи',current:'${current.completed}',previous:'${previous.completed}'),
            Divider(height:18,color:palette.border.withValues(alpha:.28)),
            _ComparisonRow(label:'Ночи с оценкой',current:'${current.rated}',previous:'${previous.rated}'),
            const AnalysisInfo(title:'Как сравниваются периоды',
              message:'Сравнение рассчитывается отдельно для каждого показателя. Нет данных — нет процента изменения. Длительность учитывается только для завершённых сессий, оценка — только там, где она действительно сохранена.'),
          ])),
        ]));
      final sections=<AnalysisMenuItem>[
        group('Режим сна','Засыпание, пробуждение, регулярность',Icons.schedule_rounded,[
          detail('Регулярность режима сна','Вся история, обычное время и отклонения',Icons.bedtime_outlined,
            (_)=>_RegularityCard(sessions:all,database:database)),
          detail('Особенности сна','Утренние отметки за выбранный период',Icons.wb_twilight,
            (_)=>MorningTagsSummaryCard(reportsFuture:reports,
              currentIds:current.sessions.where((s)=>!s.isOpen).map((s)=>s.id).toList(),
              previousIds:previous.sessions.where((s)=>!s.isOpen).map((s)=>s.id).toList())),
        ]),
        group('Динамика и сравнения','Периоды, дни недели, закономерности',Icons.insights_rounded,[
          comparison,
          link('Сравнить сон по дням недели','Средние показатели по дням',Icons.date_range_outlined,
            (_)=>WeekdayComparisonScreen(database:database)),
          link('Сравнить любые два периода','Выбор двух интервалов',Icons.compare_arrows_rounded,
            (_)=>SleepPeriodComparisonScreen(database:database)),
          link('Моя динамика сна','Изменения во времени',Icons.show_chart_rounded,
            (_)=>SleepDynamicsScreen(database:database)),
          detail('Сравнение по отметкам','Сочетания отметок и показатели',Icons.sell_outlined,
            (_)=>TagSleepComparisonCard(database:database,sessions:all,start:start,endExclusive:end)),
          link('Динамика закономерностей','Изменения связей по месяцам',Icons.show_chart_rounded,
            (_)=>TagSleepTrendsScreen(database:database)),
          link('История предложений сравнений','Сохранённые предложения',Icons.history_rounded,
            (_)=>ComparisonSuggestionHistoryScreen(database:database)),
        ]),
        group('Что влияет на мой сон','Привычки, активность, погода',Icons.eco_outlined,[
          detail('Экранное время перед сном','Ручные отметки и сравнение',Icons.smartphone_rounded,
            (_)=>ScreenTimeAnalysisCard(database:database,sessions:current.sessions,periodLabel:periodLabel)),
          detail('Дневной сон','Записи дневного отдыха',Icons.wb_sunny_outlined,
            (_)=>DaytimeSleepCard(database:database,sessions:current.sessions)),
          detail('Дневная активность','Импорт доступных данных Apple Health',Icons.directions_walk_rounded,
            (_)=>ActivitySummaryCard(database:database)),
          detail('Физическая активность перед сном','Шаги, энергия, упражнения',Icons.fitness_center_rounded,
            (_)=>ActivityAnalysisCard(database:database,sessions:current.sessions)),
          detail('Погода и сон','Город и погодная история',Icons.cloud_outlined,
            (_)=>WeatherAnalysisCard(database:database,sessions:current.sessions)),
          link('Сопоставить сон с фазами Луны','Лунная аналитика',Icons.nightlight_round,
            (_)=>MoonPhaseScreen(database:database)),
          detail('Микроклимат спальни','Сохранённая история измерений',Icons.thermostat_outlined,
            (_)=>_ClimateSummary(database:database)),
        ]),
        detail('Звуки ночи','Храп, кашель, разговоры',Icons.graphic_eq_rounded,
          (_)=>AudioEventAnalysisCard(database:database,
            currentSessions:current.sessions,previousSessions:previous.sessions)),
        group('Моя потребность во сне','Индивидуальная длительность и прогноз',Icons.nights_stay_outlined,[
          detail('Моя индивидуальная продолжительность сна','Оценка по истории сна и самочувствия',Icons.bedtime_outlined,
            (_)=>IndividualSleepNeedCard(database:database)),
          link('Персональный прогноз сна','Индивидуальный прогноз',Icons.schedule_rounded,
            (_)=>SleepForecastScreen(database:database)),
        ]),
        group('Отчёты','Периодические и месячные',Icons.description_outlined,[
          link('Периодические отчёты','История и экспорт',Icons.description_outlined,
            (_)=>PeriodicReportsScreen(database:database)),
          link('Месячные отчёты по дневным отметкам','Сводки по отметкам здоровья',Icons.event_note_rounded,
            (_)=>HealthDayTagMonthlyReportsScreen(database:database)),
        ]),
      ];

      return ListView(
        key:const PageStorageKey('analysis-overview'),
        padding:const EdgeInsets.fromLTRB(16,12,16,24),
        children:[
          Text('Анализ сна',style:Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height:12),
          SegmentedButton<AnalysisPeriod>(
            style:ButtonStyle(
              foregroundColor:WidgetStatePropertyAll(palette.accent),
              backgroundColor:WidgetStateProperty.resolveWith((states)=>states.contains(WidgetState.selected)
                ?palette.accent.withValues(alpha:.19):palette.top.withValues(alpha:.30)),
              side:WidgetStatePropertyAll(BorderSide(color:palette.border)),
            ),
            segments:const [
              ButtonSegment(value:AnalysisPeriod.week,label:Text('Неделя')),
              ButtonSegment(value:AnalysisPeriod.month,label:Text('Месяц')),
              ButtonSegment(value:AnalysisPeriod.year,label:Text('Год')),
            ],
            showSelectedIcon:false,
            selected:{_period},
            onSelectionChanged:(value)=>setState(() {
              _period=value.first;_anchor=DateTime.now();
            }),
          ),
          Row(children:[
            IconButton(tooltip:'Предыдущий период',onPressed:()=>_shift(-1),icon:const Icon(Icons.chevron_left)),
            Expanded(child:Text(periodLabel,textAlign:TextAlign.center,
              style:const TextStyle(fontWeight:FontWeight.w600))),
            IconButton(tooltip:'Следующий период',
              onPressed:start.isBefore(SleepAnalytics.periodStart(DateTime.now(),_period))?()=>_shift(1):null,
              icon:const Icon(Icons.chevron_right)),
            IconButton(tooltip:'Обновить данные',onPressed:_reload,icon:const Icon(Icons.refresh_rounded)),
          ]),
          if(snapshot.connectionState==ConnectionState.waiting)
            const Padding(padding:EdgeInsets.all(24),child:Center(child:CircularProgressIndicator()))
          else if(snapshot.hasError)
            SectionCard(child:Text('Не удалось загрузить аналитику: ${snapshot.error}'))
          else ...[
            AnalysisOverviewMetrics(
              duration:current.averageDurationMinutes==null?'—':_duration(current.averageDurationMinutes),
              durationDetail:'${current.completed} завершённых ${_nightWord(current.completed)}',
              rating:current.averageRating==null?'—':'${current.averageRating!.toStringAsFixed(1)} / 5',
              ratingDetail:current.rated==0?'Нет оценок':'${current.rated} ${_ratingWord(current.rated)}',
              onTap:()=>_openSection(context,comparison)),
            const SizedBox(height:10),
            SectionCard(padding:const EdgeInsets.fromLTRB(12,10,12,12),child:Column(
              crossAxisAlignment:CrossAxisAlignment.start,children:[
                Row(children:[
                  Expanded(child:Text(switch(_period) {
                    AnalysisPeriod.week=>'Продолжительность по дням',
                    AnalysisPeriod.month=>'Продолжительность по неделям',
                    AnalysisPeriod.year=>'Продолжительность по месяцам',
                  },style:const TextStyle(fontWeight:FontWeight.w600))),
                  const AnalysisInfo(iconOnly:true,title:'Продолжительность',
                    message:'Среднее по завершённым записям. Шкала 0–12 часов для сравнения периодов. Нажми на день, неделю или месяц для подробностей. Прочерк — нет данных, а не ноль.'),
                ]),
                _DurationChart(values:chart,period:_period,
                  onTap:(index)=>_showChartDetails(context,all,start,previousStart,index)),
              ])),
            const SizedBox(height:16),
            Text('Подробный анализ',style:Theme.of(context).textTheme.titleMedium),
            const SizedBox(height:8),
            AnalysisSectionMenu(items:sections,onOpen:(item)=>_openSection(context,item)),
            const AnalysisInfo(title:'Где посмотреть другие показатели',
              message:'Подробные физиологические измерения и сравнение периодов доступны в разделе «Моё здоровье». Фазы сна и показатели отдельной ночи — в карточке этой ночи.'),
          ],
        ],
      );
    },
  );
}

String _duration(double? minutes) {
  if (minutes == null) return 'Недостаточно данных';
  final value = minutes.round();
  return '${value ~/ 60} ч ${value % 60} мин';
}

String _nightWord(int count) {
  final n = count % 10;
  final n100 = count % 100;
  if (n == 1 && n100 != 11) return 'ночь';
  if (n >= 2 && n <= 4 && (n100 < 12 || n100 > 14)) return 'ночи';
  return 'ночей';
}

String _ratingWord(int count) => count == 1 ? 'оценка' : (count >= 2 && count <= 4 ? 'оценки' : 'оценок');

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.title, required this.value, required this.detail, required this.currentValue, required this.previousValue, required this.unit});
  final String title, value, detail, unit;
  final double? currentValue;
  final double? previousValue;

  @override
  Widget build(BuildContext context) {
    final hasComparison = currentValue != null && previousValue != null;
    String? changeLabel;
    IconData? changeIcon;
    Color? changeColor;
    if (hasComparison) {
      final difference = currentValue! - previousValue!;
      if (unit == 'мин' && previousValue! > 0) {
        final percent = difference / previousValue! * 100;
        changeLabel = '${percent > 0 ? '+' : ''}${percent.toStringAsFixed(0)}%';
      } else if (unit == 'балл') {
        changeLabel = '${difference > 0 ? '+' : ''}${difference.toStringAsFixed(1)} балла';
      }
      if (difference > 0) {
        changeIcon = Icons.trending_up_rounded;
        changeColor = AppTheme.teal;
      } else if (difference < 0) {
        changeIcon = Icons.trending_down_rounded;
        changeColor = const Color(0xFFFFA6B5);
      } else {
        changeIcon = Icons.trending_flat_rounded;
        changeColor = AppTheme.muted;
      }
    }
    return SectionCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(color: AppTheme.chromeMuted)),
      const SizedBox(height: 7),
      Text(value, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
      const SizedBox(height: 5),
      Row(children: [
        Expanded(child: Text(detail, style: const TextStyle(color: AppTheme.chromeMuted, fontSize: 12))),
        if (hasComparison && changeLabel != null) ...[
          Icon(changeIcon, size: 16, color: changeColor),
          const SizedBox(width: 3),
          Text(changeLabel, style: TextStyle(color: changeColor, fontSize: 12, fontWeight: FontWeight.w700)),
        ],
      ]),
      if (previousValue != null) ...[
        const SizedBox(height: 5),
        Text('Предыдущий период: ${unit == 'мин' ? _duration(previousValue) : '${previousValue!.toStringAsFixed(1)} из 5'}',
          style: const TextStyle(color: AppTheme.chromeMuted, fontSize: 11)),
      ],
    ]));
  }
}

class _ComparisonRow extends StatelessWidget {
  const _ComparisonRow({required this.label, required this.current, required this.previous});
  final String label, current, previous;
  @override
  Widget build(BuildContext context) => Row(children: [
    Expanded(child: Text(label, style: const TextStyle(color: AppTheme.chromeMuted))),
    Text(current, style: const TextStyle(fontWeight: FontWeight.w600)),
    const SizedBox(width: 12),
    Text('пред. $previous', style: const TextStyle(color: AppTheme.chromeMuted, fontSize: 12)),
  ]);
}

class _DurationChart extends StatelessWidget {
  const _DurationChart({required this.values, required this.period, required this.onTap});
  final List<double?> values;
  final AnalysisPeriod period;
  final ValueChanged<int> onTap;
  @override
  Widget build(BuildContext context) {
    final labels = switch (period) {
      AnalysisPeriod.week => const ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'],
      AnalysisPeriod.month => List.generate(5, (i) => '${i + 1} нед.'),
      AnalysisPeriod.year => const ['Ян', 'Фев', 'Мар', 'Апр', 'Май', 'Июн', 'Июл', 'Авг', 'Сен', 'Окт', 'Ноя', 'Дек'],
    };
    const maxValue=720.0;
    final palette=WeatherGlassPalette.of(context);
    return LayoutBuilder(builder:(context,constraints) {
      final scale=MediaQuery.textScalerOf(context).scale(10)/10;
      final minWidth=values.length*(values.length>7?32.0:38.0)*scale.clamp(1.0,2.0);
      final width=constraints.maxWidth>minWidth?constraints.maxWidth:minWidth;
      return SingleChildScrollView(scrollDirection:Axis.horizontal,child:SizedBox(width:width.toDouble(),
        child:Row(crossAxisAlignment:CrossAxisAlignment.end,children:[
          for(var i=0;i<values.length;i++) Expanded(child:Semantics(button:true,
            label:'${labels[i]}: ${values[i]==null?'Нет данных':_duration(values[i])}',
            child:InkWell(onTap:()=>onTap(i),borderRadius:BorderRadius.circular(8),
              child:Column(mainAxisSize:MainAxisSize.min,children:[
                Text(values[i]==null?'—':values[i]!<60?'${values[i]!.round()} м':
                  '${(values[i]!/60).toStringAsFixed(1).replaceAll('.',',')} ч',
                  maxLines:1,style:TextStyle(fontSize:9,color:palette.muted)),
                const SizedBox(height:4),
                SizedBox(height:72,child:Stack(alignment:Alignment.bottomCenter,children:[
                  Align(alignment:Alignment.center,child:Divider(height:1,color:palette.border.withValues(alpha:.12))),
                  if(values[i]!=null) Container(
                    height:(values[i]!/maxValue*70).clamp(values[i]!>0?2.0:0.0,70.0).toDouble(),
                    width:12,decoration:BoxDecoration(color:AppTheme.teal,borderRadius:BorderRadius.circular(6))),
                ])),
                Divider(height:1,color:palette.border.withValues(alpha:.25)),
                const SizedBox(height:5),
                Text(labels[i],style:TextStyle(fontSize:10,color:palette.muted)),
              ])))),
        ])));
    });
  }
}


class _ClimateSummary extends StatelessWidget {
  const _ClimateSummary({required this.database});
  final SleepDatabase database;

  Future<List<Map<String, Object?>>> _loadSamples() async {
    final selectedDevice = await database.getAppMetadata('yandex_selected_device_id');
    final all = await database.getClimateSamples(from: DateTime.now().subtract(const Duration(days: 30)));
    final device = selectedDevice != null && selectedDevice.isNotEmpty ? selectedDevice : (all.isEmpty ? null : all.last['device_id']);
    return device == null ? const [] : all.where((row) => row['device_id'] == device).toList();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, Object?>>>(
    future: _loadSamples(),
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) return const SectionCard(child: LinearProgressIndicator());
      if (snapshot.hasError) return SectionCard(child: Text('Не удалось загрузить климатические измерения: ${snapshot.error}'));
      final samples = snapshot.data ?? const <Map<String, Object?>>[];
      final temperature = ClimateMetricSummary.fromSamples(
        samples, metricType: 'temperature', expectedInterval: const Duration(minutes: 15),
      );
      final humidity = ClimateMetricSummary.fromSamples(
        samples, metricType: 'humidity', expectedInterval: const Duration(minutes: 15),
      );
      return SectionCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Микроклимат спальни', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 5),
        const Text('История сохранённых показаний за последние 30 дней', style: TextStyle(color: AppTheme.chromeMuted, fontSize: 12)),
        const SizedBox(height: 12),
        _ClimateMetricLine(title: 'Температура', summary: temperature, samples: samples, metricType: 'temperature'),
        const Divider(height: 18, color: AppTheme.surfaceLight),
        _ClimateMetricLine(title: 'Влажность', summary: humidity, samples: samples, metricType: 'humidity'),
        const SizedBox(height: 8),
        Text('Всего измерений: ${samples.length}. Автоматический сбор с датчика отключён; исторические измерения сохранены. Отсутствующие интервалы не заполняются искусственными данными.',
          style: const TextStyle(color: AppTheme.chromeMuted, fontSize: 11, height: 1.4)),
      ]));
    },
  );
}

class _ClimateMetricLine extends StatelessWidget {
  const _ClimateMetricLine({required this.title, required this.summary, required this.samples, required this.metricType});
  final String title;
  final ClimateMetricSummary? summary;
  final List<Map<String, Object?>> samples;
  final String metricType;

  @override
  Widget build(BuildContext context) {
    final value = summary;
    if (value == null) {
      return Row(children: [Expanded(child: Text(title)), const Text('Нет измерений', style: TextStyle(color: AppTheme.chromeMuted))]);
    }
    final last = DateFormat('d MMM, HH:mm', 'ru').format(value.lastMeasuredAt);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
      const SizedBox(height: 5),
      Text('Мин. ${value.minimum.toStringAsFixed(1)}${value.unit} · сред. ${value.average.toStringAsFixed(1)}${value.unit} · макс. ${value.maximum.toStringAsFixed(1)}${value.unit}', style: const TextStyle(fontSize: 12)),
      Text('Стандартное отклонение (σ): ${value.standardDeviation.toStringAsFixed(2)}${value.unit}', style: const TextStyle(color: AppTheme.chromeMuted, fontSize: 11)),
      Text('Последнее: ${value.lastValue.toStringAsFixed(1)}${value.unit} · $last · точек: ${value.count}', style: const TextStyle(color: AppTheme.chromeMuted, fontSize: 11)),
      if (value.coveragePercent != null)
        Text('Покрытие 15-минутного интервала: ${value.coveragePercent!.toStringAsFixed(0)}%', style: const TextStyle(color: AppTheme.chromeMuted, fontSize: 11)),
      const SizedBox(height: 8),
      ClimateTrendChart(samples: samples, metricType: metricType, unit: value.unit),
    ]);
  }
}


class _RegularityCard extends StatelessWidget {
  const _RegularityCard({required this.sessions, required this.database});
  final List<SleepSession> sessions;
  final SleepDatabase database;

  String _clock(int? minute) {
    if (minute == null) return 'Недостаточно данных';
    final hour = (minute ~/ 60).toString().padLeft(2, '0');
    final valueMinute = (minute % 60).toString().padLeft(2, '0');
    return '$hour:$valueMinute';
  }

  String _spread(double? value) =>
      value == null ? '—' : '±${value.round()} мин';

  String _duration(int? value) {
    if (value == null) return '—';
    return '${value ~/ 60} ч ${value % 60} мин';
  }

  @override
  Widget build(BuildContext context) {
    final result = SleepRegularityAnalysis.calculate(sessions);
    final outliers = result.nights.where((night) => night.isOutlier).toList()
      ..sort((a, b) => (b.bedtimeDeviation + b.wakeDeviation)
          .compareTo(a.bedtimeDeviation + a.wakeDeviation));
    return SectionCard(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Регулярность режима сна', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        const Text('Вся доступная история',style:TextStyle(fontSize:12,color:AppTheme.chromeMuted)),
        const SizedBox(height: 7),
        Text('Фактические ночи: ${result.nights.length} · исключено неполных или изменённых записей: ${result.excludedCount}',
          style: const TextStyle(color: AppTheme.chromeMuted, fontSize: 12)),
        if (!result.isReliable) ...[
          const SizedBox(height: 9),
          const Text('Пока недостаточно сопоставимых ночей для надёжной оценки. Нужно не менее 7 фактических записей.',
            style: TextStyle(color: AppTheme.chromeMuted, fontSize: 12, height: 1.4)),
        ],
        const SizedBox(height: 12),
        _RegularityValueRow(label: 'Типичное засыпание', value: _clock(result.typicalBedtimeMinute)),
        _RegularityValueRow(label: 'Разброс засыпания', value: _spread(result.bedtimeMad)),
        const Divider(height: 18, color: AppTheme.surfaceLight),
        _RegularityValueRow(label: 'Типичное пробуждение', value: _clock(result.typicalWakeMinute)),
        _RegularityValueRow(label: 'Разброс пробуждения', value: _spread(result.wakeMad)),
        const Divider(height: 18, color: AppTheme.surfaceLight),
        _RegularityValueRow(label: 'Типичная длительность', value: _duration(result.typicalDurationMinutes)),
        _RegularityValueRow(label: 'Разброс длительности', value: _spread(result.durationMad)),
        if (result.isReliable && outliers.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text('Ночи с заметными отклонениями', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          ...outliers.take(5).map((night) => ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(DateFormat('d MMMM yyyy', 'ru').format(night.session.startedAt)),
            subtitle: Text('Засыпание: ${night.bedtimeDeviation} мин · пробуждение: ${night.wakeDeviation} мин'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => SleepSessionDetailScreen(database: database, session: night.session),
            )),
          )),
        ],
        const SizedBox(height: 8),
        const AnalysisInfo(title:'Как рассчитана регулярность',
          message:'Расчёт по всей доступной истории, независимо от выбранной недели или месяца. Типичное время рассчитывается по медиане, разброс — по медианному абсолютному отклонению. Используются только завершённые фактические интервалы; ручные, изменённые и неполные записи не включаются в статистику. Время суток учитывает переход через полночь. При смене часового пояса историческое локальное время может быть ограничено текущими данными устройства.'),
      ],
    ));
  }
}

class _RegularityValueRow extends StatelessWidget {
  const _RegularityValueRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(children: [
      Expanded(child: Text(label, style: const TextStyle(color: AppTheme.chromeMuted))),
      const SizedBox(width: 12),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
    ]),
  );
}
