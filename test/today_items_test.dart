import 'package:flutter_test/flutter_test.dart';
import 'package:transfarmation/features/home/domain/today_items.dart';
import 'package:transfarmation/features/labor_management/domain/entities/labor_models.dart';
import 'package:transfarmation/features/weather/domain/entities/weather.dart';

void main() {
  final now = DateTime(2026, 11, 3, 9);

  WeatherAlert alert(String id, String severity, {DateTime? at, String advice = ''}) => WeatherAlert(
    id: id, type: 'storm', title: 'Alert $id', description: 'desc $id', severity: severity,
    region: 'Mashonaland', timestamp: at ?? now, actionAdvice: advice,
  );

  FarmTask task(String id, DateTime date, {String status = 'pending'}) =>
      FarmTask(id: id, name: 'Task $id', date: date, status: status);

  SeasonalActivity season(String id, String crop, int from, int to, {String priority = 'recommended'}) =>
      SeasonalActivity(
        id: id, crop: crop, activity: 'land_prep', description: 'Prepare $crop',
        monthStart: from, monthEnd: to, regions: const [], priority: priority,
      );

  List<TodayItem> build({
    List<WeatherAlert> weather = const [],
    List<FarmTask> tasks = const [],
    List<SeasonalActivity> calendar = const [],
    Set<String> grows = const {},
  }) => TodayItems.build(now: now, weather: weather, tasks: tasks, calendar: calendar, grows: grows);

  test('nothing to show gives an empty list', () {
    expect(build(), isEmpty);
  });

  test('only serious, recent weather is shown, critical first, with the advice', () {
    final items = build(weather: [
      alert('info', 'info'),
      alert('old', 'warning', at: now.subtract(const Duration(days: 3))),
      alert('warn', 'warning', advice: 'Cover seedlings'),
      alert('crit', 'critical'),
    ]);
    expect(items.map((i) => i.title), ['Alert crit', 'Alert warn']);
    expect(items.last.detail, 'Cover seedlings');
    expect(items.every((i) => i.kind == TodayKind.weather), isTrue);
  });

  test('overdue tasks come before tasks due today; done and future tasks are left out', () {
    final items = build(tasks: [
      task('today', DateTime(2026, 11, 3, 17)),
      task('late', DateTime(2026, 11, 1)),
      task('done', DateTime(2026, 11, 1), status: 'completed'),
      task('later', DateTime(2026, 11, 4)),
      task('going', DateTime(2026, 11, 3), status: 'in_progress'),
    ]);
    expect(items.map((i) => i.title), ['Task late', 'Task going', 'Task today']);
    expect(items.first.detail, 'Overdue by 2 days');
    expect(items[1].detail, 'In progress');
    expect(items[2].detail, 'Due today');
  });

  test('the crop calendar shows only crops the farmer grows, in season, most important first', () {
    final items = build(
      grows: {'Maize', 'soybeans'},
      calendar: [
        season('a', 'Maize', 10, 12, priority: 'optional'),
        season('b', 'Soya Beans', 11, 11, priority: 'critical'),
        season('c', 'Tobacco', 11, 11),
        season('d', 'Maize', 1, 3),
      ],
    );
    expect(items.map((i) => i.title), ['Soya Beans: land prep', 'Maize: land prep']);
  });

  test('a calendar window that wraps the year end counts', () {
    final items = build(grows: {'Maize'}, calendar: [season('w', 'Maize', 10, 2)]);
    expect(items, hasLength(1));
    expect(build(grows: {'Maize'}, calendar: [season('x', 'Maize', 12, 2)]), isEmpty);
  });

  test('at most five lines are shown, most urgent kept', () {
    final items = build(
      weather: [alert('w1', 'critical')],
      tasks: [for (var i = 0; i < 8; i++) task('t$i', DateTime(2026, 11, 3))],
    );
    expect(items, hasLength(5));
    expect(items.first.kind, TodayKind.weather);
  });
}
