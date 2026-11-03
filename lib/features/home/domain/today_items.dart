import '../../labor_management/domain/entities/labor_models.dart';
import '../../weather/domain/entities/weather.dart';

enum TodayKind { weather, overdueTask, task, season }

/// One line on the home screen's "Today" card.
class TodayItem {
  const TodayItem({
    required this.kind,
    required this.title,
    required this.detail,
    required this.route,
    this.detailKey,
    this.count,
  });

  final TodayKind kind;
  final String title;

  /// English text for [detail]. When [detailKey] is set, the screen shows that
  /// translated text instead, with `{n}` replaced by [count].
  final String detail;
  final String route;
  final String? detailKey;
  final int? count;
}

/// What a farmer should look at today, worked out on the phone from data it
/// already holds: weather warnings, farm tasks and the crop calendar. No server
/// is needed, so it works offline.
class TodayItems {
  TodayItems._();

  /// A weather warning stays on the card this long.
  static const weatherFreshness = Duration(days: 2);

  /// The card shows at most this many lines.
  static const maxItems = 5;

  static String _cropKey(String name) {
    final n = name.trim().toLowerCase();
    if (n.startsWith('soy')) return 'soya beans';
    if (n == 'tomato') return 'tomatoes';
    return n;
  }

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Most urgent first: weather warnings, overdue tasks, tasks for today, then
  /// what the crop calendar says is due this month for crops the farmer grows.
  static List<TodayItem> build({
    required DateTime now,
    required List<WeatherAlert> weather,
    required List<FarmTask> tasks,
    required List<SeasonalActivity> calendar,
    required Set<String> grows,
  }) {
    final today = _day(now);
    final out = <TodayItem>[];

    final alerts = weather.where((w) {
      final serious = w.severity == 'warning' || w.severity == 'critical';
      return serious && now.difference(w.timestamp) <= weatherFreshness;
    }).toList()
      ..sort((a, b) {
        final bySeverity = (b.severity == 'critical' ? 1 : 0) - (a.severity == 'critical' ? 1 : 0);
        return bySeverity != 0 ? bySeverity : b.timestamp.compareTo(a.timestamp);
      });
    for (final w in alerts) {
      out.add(TodayItem(
        kind: TodayKind.weather,
        title: w.title,
        detail: w.actionAdvice.isNotEmpty ? w.actionAdvice : w.description,
        route: '/weather',
      ));
    }

    final open = tasks.where((t) => t.status != 'completed').toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    for (final t in open) {
      final due = _day(t.date);
      if (due.isBefore(today)) {
        final days = today.difference(due).inDays;
        out.add(TodayItem(
          kind: TodayKind.overdueTask,
          title: t.name,
          detail: 'Overdue by $days day${days == 1 ? '' : 's'}',
          detailKey: days == 1 ? 'today.overdue.one' : 'today.overdue.many',
          count: days,
          route: '/labor-management',
        ));
      }
    }
    for (final t in open) {
      if (_day(t.date) == today) {
        out.add(TodayItem(
          kind: TodayKind.task,
          title: t.name,
          detail: t.status == 'in_progress' ? 'In progress' : 'Due today',
          detailKey: t.status == 'in_progress' ? 'today.inProgress' : 'today.dueToday',
          route: '/labor-management',
        ));
      }
    }

    final owned = grows.map(_cropKey).toSet();
    final inSeason = calendar.where((a) {
      if (!owned.contains(_cropKey(a.crop))) return false;
      final m = now.month;
      // A window can wrap the year end (for example November to February).
      return a.monthStart <= a.monthEnd
          ? m >= a.monthStart && m <= a.monthEnd
          : m >= a.monthStart || m <= a.monthEnd;
    }).toList()
      ..sort((a, b) {
        int rank(String p) => p == 'critical' ? 0 : p == 'recommended' ? 1 : 2;
        return rank(a.priority).compareTo(rank(b.priority));
      });
    for (final a in inSeason) {
      out.add(TodayItem(
        kind: TodayKind.season,
        title: '${a.crop}: ${a.activity.replaceAll('_', ' ')}',
        detail: a.description,
        route: '/knowledge',
      ));
    }

    return out.take(maxItems).toList();
  }
}
