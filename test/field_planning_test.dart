import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:transfarmation/core/alerts/proactive_alerts.dart';
import 'package:transfarmation/core/database/sqlite_service.dart';
import 'package:transfarmation/features/farm_records/domain/crop_schedule.dart';
import 'package:transfarmation/features/farm_records/domain/entities/farm.dart';
import 'package:transfarmation/features/farm_records/domain/field_boundary.dart';
import 'package:transfarmation/features/farm_records/infrastructure/datasource/local/farm_sqlite.dart';
import 'package:transfarmation/features/weather/domain/entities/weather.dart';

/// A square about 100 m by 100 m (1 hectare) near Mutoko.
List<GeoPoint> square({double lat = -17.4, double lon = 32.2, double metres = 100}) {
  final dLat = metres / 110540.0;
  final dLon = metres / (111320.0 * 0.9542); // cos(17.4 degrees)
  return [
    GeoPoint(lat, lon),
    GeoPoint(lat, lon + dLon),
    GeoPoint(lat + dLat, lon + dLon),
    GeoPoint(lat + dLat, lon),
  ];
}

void main() {
  group('field boundary', () {
    test('works out the area of a walked field', () {
      expect(FieldBoundary(square()).areaHectares, closeTo(1.0, 0.03));
      expect(FieldBoundary(square(metres: 200)).areaHectares, closeTo(4.0, 0.1));
    });

    test('the order the corners are walked in does not change the area', () {
      final pts = square();
      expect(FieldBoundary(pts.reversed.toList()).areaHectares, closeTo(FieldBoundary(pts).areaHectares, 1e-9));
    });

    test('a proper outline is valid', () {
      expect(FieldBoundary(square()).problem, isNull);
      expect(FieldBoundary(square()).isValid, isTrue);
    });

    test('fewer than three corners is refused with a plain message', () {
      final b = FieldBoundary(square().take(2).toList());
      expect(b.isValid, isFalse);
      expect(b.problem, contains('at least 3'));
      expect(b.areaHectares, 0);
    });

    test('a corner outside Zimbabwe is refused', () {
      final b = FieldBoundary([...square().take(3), const GeoPoint(-26.2, 28.0)]);
      expect(b.problem, contains('outside Zimbabwe'));
    });

    test('a tiny outline is refused (a missed walk)', () {
      expect(FieldBoundary(square(metres: 3)).problem, contains('too small'));
    });

    test('edges that cross (corners recorded out of order) are refused', () {
      final s = square();
      final bowTie = [s[0], s[2], s[1], s[3]];
      expect(FieldBoundary(bowTie).problem, contains('cross'));
    });

    test('the same corner recorded twice is ignored', () {
      var b = const FieldBoundary([]);
      b = b.withPoint(const GeoPoint(-17.4, 32.2));
      final again = b.withPoint(const GeoPoint(-17.400005, 32.200005)); // about 0.7 m away
      expect(again.points, hasLength(1));
      expect(b.withPoint(const GeoPoint(-17.4, 32.201)).points, hasLength(2));
    });

    test('undo removes the last corner', () {
      final b = FieldBoundary(square());
      expect(b.withoutLast().points, hasLength(3));
      expect(const FieldBoundary([]).withoutLast().points, isEmpty);
    });

    test('says when the walked size is far from the size entered', () {
      final b = FieldBoundary(square()); // about 1 ha
      expect(b.differsFromDeclared(1.0), isFalse);
      expect(b.differsFromDeclared(1.2), isFalse);
      expect(b.differsFromDeclared(2.0), isTrue);
      expect(b.differsFromDeclared(0), isFalse);
    });

    test('survives being saved as text and read back, and bad text gives an empty outline', () {
      final b = FieldBoundary(square());
      final back = FieldBoundary.fromJsonText(b.toJsonText());
      expect(back.points, b.points);
      expect(FieldBoundary.fromJsonText('not json').points, isEmpty);
      expect(FieldBoundary.fromJsonText(null).points, isEmpty);
      expect(FieldBoundary.fromList([{'lat': -17.4, 'lon': 32.2}]).points, hasLength(1));
      expect(FieldBoundary.fromList(['bad']).points, isEmpty);
    });
  });

  group('crop schedule', () {
    final planted = DateTime(2026, 11, 1);

    test('places stages on real dates counted from the planting date', () {
      final stages = CropSchedule.forPlanting(crop: 'Tobacco', plantedDate: planted, now: DateTime(2026, 11, 2));
      final topping = stages.firstWhere((s) => s.stage.id == 'tob-top');
      expect(topping.from, DateTime(2026, 11, 1).add(const Duration(days: 56)));
      expect(topping.to, DateTime(2026, 11, 1).add(const Duration(days: 77)));
      expect(topping.state, StageState.upcoming);
    });

    test('states are upcoming, now and past', () {
      DateTime on(int day) => planted.add(Duration(days: day));
      final early = CropSchedule.forPlanting(crop: 'maize', plantedDate: planted, now: on(1));
      expect(early.every((s) => s.state == StageState.upcoming), isTrue);

      final mid = CropSchedule.forPlanting(crop: 'maize', plantedDate: planted, now: on(30));
      expect(mid.firstWhere((s) => s.stage.id == 'mz-top').state, StageState.now);
      expect(mid.firstWhere((s) => s.stage.id == 'mz-weed1').state, StageState.past);

      final late = CropSchedule.forPlanting(crop: 'maize', plantedDate: planted, now: on(400));
      expect(late.every((s) => s.state == StageState.past), isTrue);
    });

    test('current is the stage under way, else the next one, else nothing', () {
      DateTime on(int day) => planted.add(Duration(days: day));
      expect(CropSchedule.current(crop: 'maize', plantedDate: planted, now: on(30))!.stage.id, 'mz-top');
      expect(CropSchedule.current(crop: 'maize', plantedDate: planted, now: on(1))!.stage.id, 'mz-weed1');
      expect(CropSchedule.current(crop: 'maize', plantedDate: planted, now: on(500)), isNull);
    });

    test('daysUntilStart counts whole days', () {
      final s = CropSchedule.forPlanting(crop: 'maize', plantedDate: planted, now: planted).first;
      expect(s.daysUntilStart(planted), 14);
      expect(s.daysUntilStart(planted.add(const Duration(days: 14))), 0);
    });

    test('crop names are matched loosely, and unknown crops have no schedule', () {
      expect(CropSchedule.hasSchedule('Soybeans'), isTrue);
      expect(CropSchedule.hasSchedule('Tomato'), isTrue);
      expect(CropSchedule.hasSchedule('  TOBACCO '), isTrue);
      expect(CropSchedule.hasSchedule('Quinoa'), isFalse);
      expect(CropSchedule.forPlanting(crop: 'Quinoa', plantedDate: planted, now: planted), isEmpty);
    });

    test('every stage has a sensible range and every id is unique', () {
      final ids = <String>{};
      for (final crop in CropSchedule.crops) {
        final stages = CropSchedule.stagesFor(crop);
        expect(stages, isNotEmpty, reason: crop);
        for (final s in stages) {
          expect(s.fromDay, lessThan(s.toDay), reason: s.id);
          expect(s.fromDay, greaterThanOrEqualTo(0), reason: s.id);
          expect(ids.add(s.id), isTrue, reason: 'duplicate id ${s.id}');
          expect(s.advice, isNotEmpty);
        }
      }
    });

    test('tobacco has the stages the Principal asked for, tomatoes have a harvest', () {
      final tob = CropSchedule.stagesFor('tobacco').map((s) => s.label).join(' | ');
      expect(tob, allOf(contains('Topping'), contains('Reaping'), contains('Grading')));
      expect(CropSchedule.stagesFor('tomatoes').map((s) => s.label), contains('Harvesting'));
    });
  });

  group('alerts counted from the planting date', () {
    final now = DateTime(2027, 1, 10);
    // Tobacco transplanted on 15 Nov 2026: topping runs 10 Jan to 31 Jan 2027, so it is under way.
    final planting = Planting('Tobacco', 'Top field', DateTime(2026, 11, 15));

    List<AppNotificationLike> build({List<Planting> plantings = const [], Set<String> grows = const {'Tobacco'}}) {
      final out = ProactiveAlerts.build(
        now: now,
        grows: grows,
        weather: const <WeatherAlert>[],
        calendar: const [
          SeasonalActivity(
            id: 'sc-t', crop: 'Tobacco', activity: 'Curing & Sale', description: 'by month',
            monthStart: 1, monthEnd: 5, regions: ['II'], priority: 'critical',
          ),
        ],
        plantings: plantings,
      );
      return [for (final n in out) AppNotificationLike(n.id, n.title)];
    }

    test('without a planting date the month-based alert is used', () {
      final out = build();
      expect(out.single.id, startsWith('stage_'));
    });

    test('with a planting date, alerts come from that date and the month-based one is skipped', () {
      final out = build(plantings: [planting]);
      expect(out.any((n) => n.id.startsWith('stage_')), isFalse);
      expect(out.any((n) => n.title.contains('Topping and suckering is under way')), isTrue);
      expect(out.every((n) => n.title.startsWith('Top field:')), isTrue);
    });

    test('a stage far in the future is not announced yet', () {
      final out = build(plantings: [planting]);
      expect(out.any((n) => n.title.contains('Grading and baling')), isFalse);
    });

    test('a stage starting within a week is announced with the days left', () {
      // Reaping starts on day 77 = 31 Jan 2027. From 25 Jan it is 6 days away.
      final out = ProactiveAlerts.build(
        now: DateTime(2027, 1, 25),
        grows: const {'Tobacco'},
        weather: const <WeatherAlert>[],
        calendar: const [],
        plantings: [planting],
      );
      expect(out.any((n) => n.title.contains('Reaping (priming) starts in 6 days')), isTrue);
    });

    test('alert ids do not change from day to day, so an alert is created once', () {
      final a = build(plantings: [planting]).map((n) => n.id).toList()..sort();
      final b = build(plantings: [planting]).map((n) => n.id).toList()..sort();
      expect(a, b);
    });

    test('a crop with no schedule keeps the month-based alerts', () {
      final out = ProactiveAlerts.build(
        now: now,
        grows: const {'Tobacco'},
        weather: const <WeatherAlert>[],
        calendar: const [
          SeasonalActivity(
            id: 'sc-t', crop: 'Tobacco', activity: 'Curing & Sale', description: 'by month',
            monthStart: 1, monthEnd: 5, regions: ['II'], priority: 'critical',
          ),
        ],
        plantings: [Planting('Quinoa', 'F', DateTime(2026, 11, 1))],
      );
      expect(out.any((n) => n.id.startsWith('stage_')), isTrue);
    });
  });

  group('saving a field with its planting date and boundary', () {
    late Directory dir;
    late Database db;

    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    setUp(() async {
      dir = Directory.systemTemp.createTempSync('field_test');
      db = await SqliteService.openAt(p.join(dir.path, 'agrolink.db'));
    });

    tearDown(() async {
      await db.close();
      try {
        dir.deleteSync(recursive: true);
      } catch (_) {}
    });

    test('both come back after saving', () async {
      final ds = FarmLocalDataSource(db);
      await ds.saveFarm(const Farm(
        id: 'farm1', name: 'Moyo Farm', farmerId: 'u1', totalHectares: 2, region: 'II',
        soilType: '', waterSource: 'rainfed', address: '',
      ));
      await ds.saveField(
        'farm1',
        FarmField(
          id: 'f1', name: 'Top field', hectares: 1, currentCrop: 'Tobacco', season: '2026/27', status: 'growing',
          plantedDate: DateTime(2026, 11, 15), boundary: FieldBoundary(square()),
        ),
      );
      final f = (await ds.getFarms('u1')).single.fields.single;
      expect(f.plantedDate, DateTime(2026, 11, 15));
      expect(f.boundary.points, hasLength(4));
      expect(f.boundary.areaHectares, closeTo(1.0, 0.03));
    });

    test('a field with neither still loads, with no date and an empty boundary', () async {
      final ds = FarmLocalDataSource(db);
      await ds.saveFarm(const Farm(
        id: 'farm1', name: 'M', farmerId: 'u1', totalHectares: 1, region: 'II',
        soilType: '', waterSource: 'rainfed', address: '',
      ));
      await ds.saveField(
        'farm1',
        const FarmField(id: 'f2', name: 'A', hectares: 1, currentCrop: 'Maize', season: 's', status: 'planted'),
      );
      final f = (await ds.getFarms('u1')).single.fields.single;
      expect(f.plantedDate, isNull);
      expect(f.boundary.points, isEmpty);
    });

    test('changing a field keeps the rest of it', () {
      const f = FarmField(id: 'f', name: 'A', hectares: 1, currentCrop: 'Maize', season: 's', status: 'planted');
      final updated = f.copyWith(plantedDate: DateTime(2026, 12, 1));
      expect(updated.name, 'A');
      expect(updated.currentCrop, 'Maize');
      expect(updated.plantedDate, DateTime(2026, 12, 1));
    });
  });
}

/// The id and title of an alert, so tests do not depend on every notification field.
class AppNotificationLike {
  final String id;
  final String title;
  AppNotificationLike(this.id, this.title);
}
