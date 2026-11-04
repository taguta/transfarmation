import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:transfarmation/core/database/sqlite_service.dart';
import 'package:transfarmation/features/marketplace/domain/entities/offer.dart';
import 'package:transfarmation/features/marketplace/domain/entities/product.dart';
import 'package:transfarmation/features/marketplace/infrastructure/repositories/offer_repository.dart';

void main() {
  late Directory dir;
  late Database db;
  late OfferRepository repo;

  final listing = Product(
    id: 'p1', sellerId: 'seller', title: 'Tomatoes, 9 kg boxes', description: '', price: 6.0,
    category: 'Vegetables', postedAt: DateTime(2026, 11, 1),
  );

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('offer_test');
    db = await SqliteService.openAt(p.join(dir.path, 'agrolink.db'));
    repo = OfferRepository(db);
  });

  tearDown(() async {
    await db.close();
    try {
      dir.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<List<Map<String, Object?>>> queue(String type) =>
      db.query('sync_queue', where: 'type = ?', whereArgs: [type]);

  /// An offer that arrived from the cloud (so it is already synced).
  Future<void> cloudOffer({String id = 'o1', String status = 'pending'}) => db.insert('marketplace_offers', {
    'id': id, 'productId': 'p1', 'productTitle': 'Tomatoes', 'sellerId': 'seller', 'buyerId': 'buyer',
    'buyerName': 'Buyer', 'listedPrice': 6.0, 'offeredPrice': 5.0, 'message': '', 'status': status,
    'createdAt': '2026-11-04T08:00:00.000Z', 'isSynced': 1,
  });

  group('making an offer', () {
    test('is saved on the phone and queued to send', () async {
      final o = await repo.makeOffer(
        product: listing, buyerId: 'buyer', buyerName: 'Tendai', price: 5.0, message: 'I can collect Friday',
      );
      expect(o.status, OfferStatus.pending);
      expect(o.listedPrice, 6.0);
      expect(o.sellerId, 'seller');

      final saved = (await repo.forBuyer('buyer')).single;
      expect(saved.offeredPrice, 5.0);
      expect(saved.message, 'I can collect Friday');
      expect(saved.isSynced, isFalse);

      final q = await queue('marketplace_offer');
      expect(q, hasLength(1));
      final payload = jsonDecode(q.single['payload'] as String) as Map;
      expect(payload['status'], 'pending');
      expect(payload['buyerId'], 'buyer');
      expect(payload['productId'], 'p1');
    });

    test('is refused on your own listing', () async {
      expect(
        () => repo.makeOffer(product: listing, buyerId: 'seller', buyerName: 'S', price: 5),
        throwsA(isA<OfferException>().having((e) => e.message, 'message', contains('own listing'))),
      );
    });

    test('is refused for a missing, zero, negative or absurd price', () async {
      for (final bad in [null, 0.0, -1.0, 2000000.0]) {
        expect(
          () => repo.makeOffer(product: listing, buyerId: 'buyer', buyerName: 'B', price: bad),
          throwsA(isA<OfferException>()),
          reason: '$bad',
        );
      }
      expect(await repo.forBuyer('buyer'), isEmpty);
    });

    test('is refused when the message is too long', () async {
      expect(
        () => repo.makeOffer(
          product: listing, buyerId: 'buyer', buyerName: 'B', price: 5, message: 'x' * (Offer.maxMessage + 1),
        ),
        throwsA(isA<OfferException>()),
      );
    });

    test('only one pending offer per buyer on a listing, until it is withdrawn', () async {
      final first = await repo.makeOffer(product: listing, buyerId: 'buyer', buyerName: 'B', price: 5);
      expect(
        () => repo.makeOffer(product: listing, buyerId: 'buyer', buyerName: 'B', price: 5.5),
        throwsA(isA<OfferException>().having((e) => e.message, 'message', contains('already have an offer'))),
      );
      await repo.withdraw(first.id, buyerId: 'buyer');
      final second = await repo.makeOffer(product: listing, buyerId: 'buyer', buyerName: 'B', price: 5.5);
      expect(second.offeredPrice, 5.5);
    });

    test('a buyer with no name is shown as "A buyer"', () async {
      final o = await repo.makeOffer(product: listing, buyerId: 'buyer', buyerName: '  ', price: 5);
      expect(o.buyerName, 'A buyer');
    });
  });

  group('the seller answering', () {
    test('accepting changes the status and sends only the answer', () async {
      await cloudOffer();
      await repo.respond('o1', sellerId: 'seller', accept: true, now: DateTime.utc(2026, 11, 5));

      final o = (await repo.forSeller('seller')).single;
      expect(o.status, OfferStatus.accepted);
      expect(o.respondedAt, DateTime.utc(2026, 11, 5));
      expect(o.isSynced, isFalse);

      final q = (await queue('marketplace_offer_response')).single;
      final payload = jsonDecode(q['payload'] as String) as Map;
      expect(payload.keys.toSet(), {'id', 'status', 'respondedAt'}, reason: 'the cloud lets the seller change nothing else');
      expect(payload['status'], 'accepted');
    });

    test('declining works the same way', () async {
      await cloudOffer();
      await repo.respond('o1', sellerId: 'seller', accept: false);
      expect((await repo.forSeller('seller')).single.status, OfferStatus.declined);
    });

    test('an offer can be answered only once', () async {
      await cloudOffer();
      await repo.respond('o1', sellerId: 'seller', accept: true);
      expect(
        () => repo.respond('o1', sellerId: 'seller', accept: false),
        throwsA(isA<OfferException>().having((e) => e.message, 'message', contains('already been'))),
      );
    });

    test('only the seller can answer, and the buyer cannot accept their own offer', () async {
      await cloudOffer();
      expect(() => repo.respond('o1', sellerId: 'buyer', accept: true), throwsA(isA<OfferException>()));
      expect(() => repo.respond('o1', sellerId: 'someone-else', accept: true), throwsA(isA<OfferException>()));
      expect((await repo.forSeller('seller')).single.status, OfferStatus.pending);
    });

    test('an unknown offer is reported, not crashed on', () async {
      expect(() => repo.respond('nope', sellerId: 'seller', accept: true), throwsA(isA<OfferException>()));
    });
  });

  group('the buyer withdrawing', () {
    test('an offer that never left the phone is simply cancelled and nothing is sent', () async {
      final o = await repo.makeOffer(product: listing, buyerId: 'buyer', buyerName: 'B', price: 5);
      await repo.withdraw(o.id, buyerId: 'buyer');

      expect((await repo.forBuyer('buyer')).single.status, OfferStatus.withdrawn);
      expect(await queue('marketplace_offer'), isEmpty, reason: 'the seller never needs to hear about it');
      expect(await queue('marketplace_offer_response'), isEmpty);
    });

    test('an offer the seller already has sends a withdrawal', () async {
      await cloudOffer();
      await repo.withdraw('o1', buyerId: 'buyer');
      final q = (await queue('marketplace_offer_response')).single;
      expect(jsonDecode(q['payload'] as String)['status'], 'withdrawn');
    });

    test('only the buyer can withdraw, and not after an answer', () async {
      await cloudOffer();
      expect(() => repo.withdraw('o1', buyerId: 'seller'), throwsA(isA<OfferException>()));
      await repo.respond('o1', sellerId: 'seller', accept: true);
      expect(() => repo.withdraw('o1', buyerId: 'buyer'), throwsA(isA<OfferException>()));
    });
  });

  group('who sees what', () {
    test('a seller sees offers on their listings and a buyer sees their own, newest first', () async {
      await cloudOffer(id: 'o1');
      await db.insert('marketplace_offers', {
        'id': 'o2', 'productId': 'p9', 'sellerId': 'other', 'buyerId': 'buyer', 'offeredPrice': 1.0,
        'status': 'pending', 'createdAt': '2026-11-05T08:00:00.000Z', 'isSynced': 1,
      });
      expect((await repo.forSeller('seller')).map((o) => o.id), ['o1']);
      expect((await repo.forSeller('other')).map((o) => o.id), ['o2']);
      expect((await repo.forBuyer('buyer')).map((o) => o.id), ['o2', 'o1']);
      expect(await repo.forBuyer('nobody'), isEmpty);
    });
  });

  group('offer rules of thumb', () {
    test('check gives plain messages', () {
      expect(Offer.check(price: 5, message: ''), isNull);
      expect(Offer.check(price: null, message: ''), contains('price'));
      expect(Offer.check(price: 5, message: 'x' * 301), contains('300'));
    });

    test('percentFromListed says how far from the asking price', () {
      Offer o(double listed, double offered) => Offer(
        id: 'x', productId: 'p', productTitle: 't', sellerId: 's', buyerId: 'b', buyerName: 'B',
        listedPrice: listed, offeredPrice: offered, createdAt: DateTime(2026),
      );
      expect(o(10, 8).percentFromListed, closeTo(-20, 1e-9));
      expect(o(10, 12).percentFromListed, closeTo(20, 1e-9));
      expect(o(0, 5).percentFromListed, 0);
    });

    test('a status that is not recognised is treated as pending, not as agreed', () {
      expect(OfferStatus.parse('weird'), OfferStatus.pending);
      expect(OfferStatus.parse(null), OfferStatus.pending);
    });

    test('an offer survives being turned into a record and back', () {
      final o = Offer(
        id: 'x', productId: 'p', productTitle: 't', sellerId: 's', buyerId: 'b', buyerName: 'B',
        listedPrice: 10, offeredPrice: 8, message: 'hi', status: OfferStatus.accepted,
        createdAt: DateTime.utc(2026, 11, 4), respondedAt: DateTime.utc(2026, 11, 5),
      );
      final back = Offer.fromMap(o.toMap());
      expect(back.status, OfferStatus.accepted);
      expect(back.offeredPrice, 8);
      expect(back.respondedAt, DateTime.utc(2026, 11, 5));
      expect(back.message, 'hi');
    });
  });
}
