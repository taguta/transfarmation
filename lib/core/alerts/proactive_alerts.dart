import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../features/auth/presentation/providers/auth_providers.dart';
import '../../features/farm_records/domain/crop_schedule.dart';
import '../../features/notifications/domain/entities/notification.dart';
import '../../features/notifications/presentation/providers/notification_providers.dart';
import '../../features/weather/domain/entities/weather.dart';
import '../../features/weather/presentation/providers/weather_providers.dart';
import '../providers/data_providers.dart';

/// A crop in a field with a known planting date.
class Planting {
  final String crop;
  final String fieldName;
  final DateTime plantedDate;
  const Planting(this.crop, this.fieldName, this.plantedDate);
}

/// Turns weather warnings and the farmer's crop calendar into notifications
/// without waiting for the farmer to open those screens.
class ProactiveAlerts {
  /// Weather warnings older than this are history, not news.
  static const weatherFreshness = Duration(days: 7);

  /// Normalises "Soybeans", "soya beans", "Soya Beans" to one key.
  static String cropKey(String name) {
    final n = name.trim().toLowerCase();
    if (n.startsWith('soy')) return 'soya beans';
    if (n == 'tomato') return 'tomatoes';
    return n;
  }

  static List<AppNotification> build({
    required DateTime now,
    required Set<String> grows,
    required List<WeatherAlert> weather,
    required List<SeasonalActivity> calendar,
    List<Planting> plantings = const [],
  }) {
    final out = <AppNotification>[];

    for (final w in weather) {
      final serious = w.severity == 'warning' || w.severity == 'critical';
      if (!serious || now.difference(w.timestamp) > weatherFreshness) continue;
      out.add(AppNotification(
        id: 'wx_${w.id}',
        title: w.title,
        body: w.actionAdvice.isNotEmpty ? w.actionAdvice : w.description,
        type: NotificationType.advisory,
        timestamp: now,
        actionRoute: '/weather',
      ));
    }

    // A field with a planting date gets alerts counted from that date. The
    // month-based calendar is then skipped for that crop, so there are no duplicates.
    final scheduled = <String>{};
    for (final pl in plantings) {
      if (!CropSchedule.hasSchedule(pl.crop)) continue;
      scheduled.add(cropKey(pl.crop));
      final planted = DateTime(pl.plantedDate.year, pl.plantedDate.month, pl.plantedDate.day);
      final stamp = '${planted.year}${planted.month.toString().padLeft(2, '0')}${planted.day.toString().padLeft(2, '0')}';
      for (final st in CropSchedule.forPlanting(crop: pl.crop, plantedDate: pl.plantedDate, now: now)) {
        if (st.state == StageState.past) continue;
        final days = st.daysUntilStart(now);
        if (st.state == StageState.upcoming && days > 7) continue;
        final when = st.state == StageState.now
            ? 'is under way'
            : days == 0
                ? 'starts today'
                : days == 1
                    ? 'starts tomorrow'
                    : 'starts in $days days';
        out.add(AppNotification(
          id: 'plan_${pl.fieldName.hashCode}_${st.stage.id}_$stamp',
          title: '${pl.fieldName}: ${st.stage.label} $when',
          body: '${st.stage.advice} ${CropSchedule.confirmNote}',
          type: NotificationType.advisory,
          timestamp: now,
          actionRoute: '/farm-records',
        ));
      }
    }

    final owned = grows.map(cropKey).toSet().difference(scheduled);
    final thisMonth = now.month;
    final nextMonth = thisMonth == 12 ? 1 : thisMonth + 1;
    final stamp = '${now.year}${thisMonth.toString().padLeft(2, '0')}';

    for (final a in calendar) {
      if (!owned.contains(cropKey(a.crop))) continue;
      final startsNow = a.monthStart == thisMonth;
      final startsNext = a.monthStart == nextMonth;
      if (!startsNow && !startsNext) continue;
      out.add(AppNotification(
        id: 'stage_${a.id}_$stamp',
        title: startsNow
            ? '${a.crop}: ${a.activity} starts this month'
            : '${a.crop}: ${a.activity} is coming up next month',
        body: a.description,
        type: NotificationType.advisory,
        timestamp: now,
        actionRoute: '/knowledge',
      ));
    }
    return out;
  }
}

/// Crops and livestock the active farmer keeps, from the local farm records.
Future<Set<String>> loadGrows(Database db, String farmerId) async {
  final crops = await db.rawQuery(
    'SELECT DISTINCT f.currentCrop AS name FROM farm_fields f '
    'JOIN farms fm ON fm.id = f.farmId WHERE fm.farmerId = ? AND f.currentCrop IS NOT NULL',
    [farmerId],
  );
  final animals = await db.rawQuery(
    'SELECT DISTINCT l.type AS name FROM livestock_records l '
    'JOIN farms fm ON fm.id = l.farmId WHERE fm.farmerId = ? AND l.type IS NOT NULL',
    [farmerId],
  );
  return {
    for (final r in [...crops, ...animals])
      if ((r['name'] as String?)?.isNotEmpty == true) r['name'] as String,
  };
}

/// Fields that have a planting date and are not harvested or fallow.
Future<List<Planting>> loadPlantings(Database db, String farmerId) async {
  final rows = await db.rawQuery(
    'SELECT f.name AS field, f.currentCrop AS crop, f.plantedDate AS planted FROM farm_fields f '
    'JOIN farms fm ON fm.id = f.farmId WHERE fm.farmerId = ? AND f.plantedDate IS NOT NULL '
    "AND f.currentCrop IS NOT NULL AND f.status NOT IN ('harvested', 'fallow')",
    [farmerId],
  );
  return [
    for (final r in rows)
      if (DateTime.tryParse(r['planted'] as String) != null)
        Planting(r['crop'] as String, r['field'] as String, DateTime.parse(r['planted'] as String)),
  ];
}

/// Runs the engine and stores any new alerts. Alert ids are deterministic, so
/// an alert is created once and a read alert stays read.
final proactiveAlertsProvider = FutureProvider<int>((ref) async {
  final db = ref.watch(databaseProvider);
  final farmerId = ref.watch(activeFarmerIdProvider);
  final weather = await ref.watch(weatherAlertsProvider.future);
  final calendar = ref.watch(seasonalCalendarProvider);
  final grows = await loadGrows(db, farmerId);
  final plantings = await loadPlantings(db, farmerId);

  final drafts = ProactiveAlerts.build(
    now: DateTime.now(),
    grows: grows,
    weather: weather,
    calendar: calendar,
    plantings: plantings,
  );

  var added = 0;
  for (final n in drafts) {
    final id = await db.insert(
      'notifications',
      n.toJson(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    if (id != 0) added++;
  }
  if (added > 0) ref.invalidate(notificationProvider);
  return added;
});
