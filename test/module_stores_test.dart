import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:transfarmation/core/database/sqlite_service.dart';
import 'package:transfarmation/features/community/domain/entities/post.dart';
import 'package:transfarmation/features/community/infrastructure/datasource/local/community_sqlite.dart';
import 'package:transfarmation/features/contracts/domain/entities/farming_contract.dart';
import 'package:transfarmation/features/contracts/infrastructure/datasource/local/contract_sqlite.dart';
import 'package:transfarmation/features/financing/domain/services/credit_scoring.dart';
import 'package:transfarmation/features/iot_devices/domain/entities/sensor_node.dart';
import 'package:transfarmation/features/iot_devices/infrastructure/datasource/local/iot_sqlite.dart';
import 'package:transfarmation/features/marketplace/domain/entities/product.dart';
import 'package:transfarmation/features/marketplace/infrastructure/datasource/local/marketplace_sqlite.dart';
import 'package:transfarmation/features/profile/domain/entities/profile_settings.dart';
import 'package:transfarmation/features/profile/infrastructure/datasource/local/profile_sqlite.dart';
import 'package:transfarmation/features/services/infrastructure/datasource/local/services_sqlite.dart';
import 'package:transfarmation/features/traceability/infrastructure/datasource/traceability_local_datasource.dart';

/// Offline stores and rules for the modules that had no tests: contracts,
/// marketplace, community, profile, IoT, services, traceability and credit scoring.
void main() {
  late Directory dir;
  late Database db;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('store_test');
    db = await SqliteService.openAt(p.join(dir.path, 'agrolink.db'));
  });

  tearDown(() async {
    await db.close();
    try {
      dir.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('contracts', () {
    test('a contract keeps its requirements and what the buyer provides', () async {
      final ds = ContractLocalDataSource(db);
      await ds.saveContract(FarmingContract(
        id: 'c1', buyerName: 'Example Buyer', buyerType: 'processor', commodity: 'Tomatoes',
        pricePerUnit: 0.4, unit: 'kg', minQuantity: 500, season: '2026/27', region: 'Mashonaland East',
        requirements: const ['Grade A only', 'Delivery by 30 Jun'], buyerProvides: const ['Seed', 'Crates'],
        deadline: DateTime(2027, 2, 1), status: 'open',
      ));
      final c = (await ds.getContracts()).single;
      expect(c.buyerName, 'Example Buyer');
      expect(c.requirements, ['Grade A only', 'Delivery by 30 Jun']);
      expect(c.buyerProvides, ['Seed', 'Crates']);
      expect(c.deadline, DateTime(2027, 2, 1));
      expect(c.status, 'open');
    });

    test('saving the same contract again replaces it', () async {
      final ds = ContractLocalDataSource(db);
      FarmingContract make(String status) => FarmingContract(
        id: 'c1', buyerName: 'B', buyerType: 'exporter', commodity: 'Maize', pricePerUnit: 1, unit: 'kg',
        minQuantity: 1, season: 's', region: 'r', deadline: DateTime(2027), status: status,
      );
      await ds.saveContract(make('open'));
      await ds.saveContract(make('applied'));
      final all = await ds.getContracts();
      expect(all, hasLength(1));
      expect(all.single.status, 'applied');
    });
  });

  group('marketplace', () {
    Product product(String id, String category) => Product(
      id: id, sellerId: 's1', title: 'Item $id', description: 'd', price: 10,
      category: category, imageUrls: const ['a.jpg'], postedAt: DateTime(2026, 11, 1),
    );

    test('products can be saved, filtered by category, found by id and removed', () async {
      final ds = MarketplaceLocalDataSource(db);
      await ds.saveProduct(product('1', 'Grain'));
      await ds.saveProduct(product('2', 'Vegetables'));

      expect(await ds.getProducts(), hasLength(2));
      expect((await ds.getProducts(category: 'Grain')).single.id, '1');
      expect((await ds.getProductById('2'))!.imageUrls, ['a.jpg']);
      expect(await ds.getProductById('nope'), isNull);

      await ds.deleteProduct('1');
      expect((await ds.getProducts()).single.id, '2');
    });
  });

  group('community', () {
    test('posts come back newest first with their tags and alert flag', () async {
      final ds = CommunityLocalDataSource(db);
      await ds.savePost(Post(
        id: 'a', author: 'Ruth', region: 'Mashonaland East', title: 'Old', content: 'x',
        time: DateTime(2026, 10, 1), replies: 0, tags: const ['maize'],
      ));
      await ds.savePost(Post(
        id: 'b', author: 'Tendai', region: 'Mashonaland East', title: 'New', content: 'y',
        time: DateTime(2026, 11, 1), replies: 3, tags: const ['pests', 'maize'], isAlert: true,
      ));
      final posts = await ds.getPosts();
      expect(posts.map((e) => e.id), ['b', 'a']);
      expect(posts.first.tags, ['pests', 'maize']);
      expect(posts.first.isAlert, isTrue);
      expect(posts.last.isAlert, isFalse);
    });
  });

  group('profile settings', () {
    test('a new user gets the defaults, and each user keeps their own settings', () async {
      final ds = ProfileLocalDataSource(db);
      final fresh = await ds.getSettings('u1');
      expect(fresh.language, 'English');

      await ds.saveSettings('u1', const ProfileSettings(smsAlerts: false, emailUpdates: true));
      final u1 = await ds.getSettings('u1');
      expect(u1.smsAlerts, isFalse);
      expect(u1.emailUpdates, isTrue);
      expect((await ds.getSettings('u2')).smsAlerts, isTrue, reason: 'another user is unaffected');
    });
  });

  group('IoT sensors', () {
    test('a sensor round-trips and re-saving updates it', () async {
      final ds = IotLocalDataSource(db);
      SensorNode node(String value) => SensorNode(
        id: 's1', name: 'Barn 1', type: 'temperature', status: 'online', battery: 80,
        currentValue: value, trend: 'stable', lastUpdated: DateTime(2026, 11, 4),
      );
      await ds.saveSensor(node('22.0'));
      await ds.saveSensor(node('24.5'));
      final all = await ds.getSensors();
      expect(all, hasLength(1));
      expect(all.single.currentValue, '24.5');
      expect(all.single.battery, 80);
    });
  });

  group('services list', () {
    test('with nothing stored, it shows the app\'s own shortcuts and no invented partners', () async {
      final list = await ServicesLocalDataSource(db).getServices();
      expect(list, isNotEmpty);
      final names = list.map((s) => s.title).join(' ');
      expect(names, isNot(contains('AgriFinance')));
      expect(names, isNot(contains('Farm Inputs Co')));
      for (final s in list) {
        expect(s.route, startsWith('/'), reason: '${s.title} must lead to a screen in the app');
      }
    });

    test('rows stored from the cloud replace the shortcuts', () async {
      await db.insert('service_partners', {
        'id': 'x', 'title': 'Real Supplier', 'subtitle': 's', 'iconCode': '1', 'colorHex': '0xFF000000', 'route': '/inputs',
      });
      final list = await ServicesLocalDataSource(db).getServices();
      expect(list.map((s) => s.title), ['Real Supplier']);
    });
  });

  group('traceability', () {
    Future<void> field(String id, String status, {String? crop = 'Tobacco', double? yieldT}) async {
      await db.insert('farm_fields', {
        'id': id, 'farmId': 'farm1', 'name': 'Field $id', 'hectares': 1.0,
        'currentCrop': crop, 'season': '2026/27', 'status': status, 'yieldTonnes': yieldT,
      });
    }

    setUp(() async {
      await db.insert('farms', {'id': 'farm1', 'name': 'Moyo Farm', 'farmerId': 'u1'});
    });

    test('only harvested fields become batches', () async {
      await field('f1', 'harvested', yieldT: 2.5);
      await field('f2', 'growing');
      await field('f3', 'planted');
      await field('f4', 'fallow', crop: null);
      final batches = await TraceabilityLocalDataSourceImpl(db).getHarvestBatches();
      expect(batches, hasLength(1));
      expect(batches.single.crop, 'Tobacco');
      expect(batches.single.farmName, 'Moyo Farm');
      expect(batches.single.weightTonnes, 2.5);
    });

    test('a harvest date and a grade are never invented', () async {
      await field('f1', 'harvested');
      final b = (await TraceabilityLocalDataSourceImpl(db).getHarvestBatches()).single;
      expect(b.harvestDate, isNull);
      expect(b.quality, isNull);
      expect(b.weightTonnes, isNull);
      expect(b.weightText, 'Not recorded');
    });

    test('batch codes differ between fields with ordinary (UUID-style) ids', () async {
      await field('3f9a1c2e-0001', 'harvested');
      await field('b71d44aa-0002', 'harvested');
      final ids = (await TraceabilityLocalDataSourceImpl(db).getHarvestBatches()).map((b) => b.id).toSet();
      expect(ids, hasLength(2));
    });
  });

  group('credit score (indicative, rule-based)', () {
    CreditScore score({
      double farm = 5, String crop = 'maize', String type = 'rainfed',
      int done = 0, int defaulted = 0, double repaid = 0,
    }) => CreditScore.calculate(
      farmSize: farm, cropType: crop, farmingType: type,
      loansCompleted: done, loansDefaulted: defaulted, totalRepaid: repaid,
    );

    test('stays between 0 and 100 and the breakdown adds up to the score', () {
      final best = score(farm: 50, crop: 'tobacco', type: 'irrigated', done: 5, repaid: 10000);
      final worst = score(farm: 0.5, crop: 'other', type: 'unknown', done: 0, defaulted: 5);
      for (final s in [best, worst]) {
        expect(s.score, inInclusiveRange(0, 100));
        expect(s.breakdown.values.fold<int>(0, (a, b) => a + b), s.score);
      }
      expect(best.score, greaterThan(worst.score));
    });

    test('a larger farm and a clean repayment record score higher', () {
      expect(score(farm: 20).score, greaterThan(score(farm: 1).score));
      expect(score(done: 4).score, greaterThan(score(done: 0).score));
    });

    test('defaulting lowers the score', () {
      expect(score(done: 2, defaulted: 2).score, lessThan(score(done: 4).score));
    });

    test('no history is neutral, not a penalty', () {
      expect(score().breakdown['Repayment History'], 15);
    });

    test('grades follow the score bands', () {
      expect(score(farm: 50, crop: 'tobacco', type: 'irrigated', done: 5, repaid: 10000).grade, 'A');
      expect(score(farm: 0.5, crop: 'other', type: 'unknown', done: 0, defaulted: 5).grade, 'E');
    });
  });
}
