import 'package:sqflite/sqflite.dart';

import '../../../../core/data/sync_outbox.dart';
import '../../domain/entities/offer.dart';
import '../../domain/entities/product.dart';

/// Offline-first offers. SQLite is the source of truth; each change is queued
/// and sent when the phone is online.
class OfferRepository {
  final Database db;
  OfferRepository(this.db);

  /// Offers on the seller's listings, newest first.
  Future<List<Offer>> forSeller(String sellerId) async {
    final rows = await db.query('marketplace_offers',
        where: 'sellerId = ?', whereArgs: [sellerId], orderBy: 'createdAt DESC');
    return rows.map(Offer.fromMap).toList();
  }

  /// The offers this buyer has made, newest first.
  Future<List<Offer>> forBuyer(String buyerId) async {
    final rows = await db.query('marketplace_offers',
        where: 'buyerId = ?', whereArgs: [buyerId], orderBy: 'createdAt DESC');
    return rows.map(Offer.fromMap).toList();
  }

  /// Makes an offer on [product]. Throws [OfferException] with a plain message
  /// when it cannot be made.
  Future<Offer> makeOffer({
    required Product product,
    required String buyerId,
    required String buyerName,
    required double? price,
    String message = '',
    DateTime? now,
    String? id,
  }) async {
    if (buyerId == product.sellerId) {
      throw OfferException('This is your own listing, so you cannot make an offer on it.');
    }
    final problem = Offer.check(price: price, message: message);
    if (problem != null) throw OfferException(problem);

    final open = await db.query(
      'marketplace_offers',
      where: "productId = ? AND buyerId = ? AND status = 'pending'",
      whereArgs: [product.id, buyerId],
      limit: 1,
    );
    if (open.isNotEmpty) {
      throw OfferException('You already have an offer waiting on this listing. Withdraw it first to make a new one.');
    }

    final at = now ?? DateTime.now();
    final offer = Offer(
      id: id ?? '${buyerId}_${product.id}_${at.microsecondsSinceEpoch}',
      productId: product.id,
      productTitle: product.title,
      sellerId: product.sellerId,
      buyerId: buyerId,
      buyerName: buyerName.trim().isEmpty ? 'A buyer' : buyerName.trim(),
      listedPrice: product.price,
      offeredPrice: price!,
      message: message.trim(),
      createdAt: at,
    );
    await db.transaction((txn) async {
      await txn.insert('marketplace_offers', {...offer.toMap(), 'isSynced': 0},
          conflictAlgorithm: ConflictAlgorithm.replace);
      await SyncOutbox.add(txn, id: 'offer_${offer.id}', type: 'marketplace_offer', payload: offer.toMap());
    });
    return offer;
  }

  /// The seller accepts or declines a pending offer.
  Future<void> respond(String offerId, {required String sellerId, required bool accept, DateTime? now}) =>
      _change(offerId, who: sellerId, asSeller: true, to: accept ? OfferStatus.accepted : OfferStatus.declined, now: now);

  /// The buyer withdraws their own pending offer.
  Future<void> withdraw(String offerId, {required String buyerId, DateTime? now}) =>
      _change(offerId, who: buyerId, asSeller: false, to: OfferStatus.withdrawn, now: now);

  Future<void> _change(
    String offerId, {
    required String who,
    required bool asSeller,
    required OfferStatus to,
    DateTime? now,
  }) async {
    final rows = await db.query('marketplace_offers', where: 'id = ?', whereArgs: [offerId], limit: 1);
    if (rows.isEmpty) throw OfferException('That offer was not found.');
    final offer = Offer.fromMap(rows.first);
    if ((asSeller ? offer.sellerId : offer.buyerId) != who) {
      throw OfferException(asSeller ? 'Only the seller can answer this offer.' : 'Only the buyer can withdraw this offer.');
    }
    if (!offer.isPending) throw OfferException('This offer has already been ${offer.status.name}.');

    final at = (now ?? DateTime.now()).toUtc().toIso8601String();
    await db.transaction((txn) async {
      if (to == OfferStatus.withdrawn && !offer.isSynced) {
        // The offer never left this phone, so nobody has seen it: just cancel it.
        await txn.update('marketplace_offers', {'status': to.name, 'respondedAt': at, 'isSynced': 1},
            where: 'id = ?', whereArgs: [offerId]);
        await txn.delete('sync_queue', where: 'id = ?', whereArgs: ['offer_$offerId']);
        return;
      }
      await txn.update('marketplace_offers', {'status': to.name, 'respondedAt': at, 'isSynced': 0},
          where: 'id = ?', whereArgs: [offerId]);
      // Only the answer is sent, never the whole offer again: the cloud rules let the
      // seller change nothing but the status.
      await SyncOutbox.add(txn, id: 'offerresp_$offerId', type: 'marketplace_offer_response',
          payload: {'id': offerId, 'status': to.name, 'respondedAt': at});
    });
  }
}

class OfferException implements Exception {
  final String message;
  OfferException(this.message);
  @override
  String toString() => message;
}
