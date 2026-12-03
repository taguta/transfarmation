import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:transfarmation/core/database/sqlite_service.dart';
import 'package:transfarmation/core/utils/app_prefs.dart';
import 'package:transfarmation/features/farm/domain/farmer_readiness.dart';
import 'package:transfarmation/features/farm/presentation/providers/readiness_providers.dart';
import 'package:transfarmation/features/farm_records/domain/entities/farm.dart';
import 'package:transfarmation/features/farm_records/infrastructure/datasource/local/farm_sqlite.dart';

Farm farm({LandTenure tenure = LandTenure.unknown, bool withField = true}) => Farm(
      id: 'f1', name: 'Home', farmerId: 'u1', totalHectares: 2, region: 'II', soilType: 'sand',
      waterSource: 'rainfed', address: 'Mutoko', latitude: -17.4, longitude: 32.2, landTenure: tenure,
      fields: [
        if (withField)
          const FarmField(id: 'x', name: 'Top', hectares: 1, currentCrop: 'Tobacco', season: '2026/27', status: 'planted'),
      ],
    );

void main() {
  late Directory dir;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    dir = Directory.systemTemp.createTempSync('tenure_test');
    Hive.init(dir.path);
  });

  tearDown(() async {
    await Hive.close();
    try {
      dir.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('land tenure is saved, changed and read back, keeping the rest of the farm', () async {
    final db = await SqliteService.openAt(p.join(dir.path, 'agrolink.db'));
    final store = FarmLocalDataSource(db);
    await store.saveFarm(farm(tenure: LandTenure.lease));
    expect((await store.getFarms('u1')).single.landTenure, LandTenure.lease);

    await store.setLandTenure('f1', LandTenure.titleDeed);
    final f = (await store.getFarms('u1')).single;
    expect(f.landTenure, LandTenure.titleDeed);
    expect(f.latitude, -17.4);
    expect(f.fields, hasLength(1));
    expect((await db.query('farms')).single['isSynced'], 0);
    await db.close();
  });

  test('an unrecognised or missing tenure counts as not stated', () {
    expect(LandTenure.parse(null), LandTenure.unknown);
    expect(LandTenure.parse('freehold?'), LandTenure.unknown);
    expect(LandTenure.parse('lease'), LandTenure.lease);
  });

  group('checklist from the phone\'s records', () {
    final now = DateTime(2026, 12, 3, 12);
    ReadinessResult build({List<Farm>? farms, List<DateTime>? opens, bool plan = true}) => buildReadiness(
          farms: farms ?? [farm(tenure: LandTenure.customary)],
          ledgerDates: [for (var i = 0; i < 4; i++) now.subtract(Duration(days: 7 * i))],
          statementOpens: opens ?? [now.subtract(const Duration(days: 1)), now.subtract(const Duration(days: 8))],
          hasPlan: plan,
          consentRecorded: true,
          now: now,
        );

    test('is ready when everything is there, and never asks for a document', () {
      final r = build();
      expect(r.isReady, isTrue);
      expect(r.checks.map((c) => c.id), isNot(contains('tenure_evidence')));
    });

    test('a farm without fields does not count', () {
      expect(build(farms: [farm(tenure: LandTenure.customary, withField: false)]).nextStep?.id, 'farm_profile');
    });

    test('tenure must be stated', () {
      expect(build(farms: [farm()]).nextStep?.id, 'land_tenure');
    });

    test('statement visits older than 30 days do not count', () {
      final r = build(opens: [now.subtract(const Duration(days: 40)), now.subtract(const Duration(days: 2))]);
      expect(r.nextStep?.id, 'statement_viewed');
    });

    test('a missing plan is reported', () {
      expect(build(plan: false).nextStep?.id, 'feasibility_plan');
    });
  });

  test('statement visits within an hour count once, and are kept per account', () async {
    final t = DateTime(2026, 12, 1, 9);
    await AppPrefs.recordStatementOpen('u1', now: t);
    await AppPrefs.recordStatementOpen('u1', now: t.add(const Duration(minutes: 20)));
    await AppPrefs.recordStatementOpen('u1', now: t.add(const Duration(days: 1)));
    expect(await AppPrefs.statementOpens('u1'), hasLength(2));
    expect(await AppPrefs.statementOpens('someone-else'), isEmpty);
  });

  test('only the newest 20 statement visits are kept', () async {
    for (var i = 0; i < 25; i++) {
      await AppPrefs.recordStatementOpen('u1', now: DateTime(2026, 1, 1).add(Duration(days: i)));
    }
    final opens = await AppPrefs.statementOpens('u1');
    expect(opens, hasLength(20));
    expect(opens.last, DateTime(2026, 1, 25));
  });
}
