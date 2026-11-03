import 'package:sqflite/sqflite.dart';
import '../../domain/entities/product.dart';
import '../../domain/repositories/marketplace_repository.dart';
import '../datasource/local/marketplace_sqlite.dart';
import 'package:transfarmation/core/data/sync_outbox.dart';

class MarketplaceRepositoryImpl implements MarketplaceRepository {
  final MarketplaceLocalDataSource local;
  final Database db;

  MarketplaceRepositoryImpl({required this.local, required this.db});

  @override
  Future<List<Product>> getProducts({String? category}) async {
    return await local.getProducts(category: category);
  }

  @override
  Future<Product> getProductById(String id) async {
    final product = await local.getProductById(id);
    if (product == null) throw Exception('Product not found offline');
    return product;
  }

  @override
  Future<void> listProduct(Product product) async {
    await local.saveProduct(product);
    await SyncOutbox.add(db, id: product.id, type: 'marketplace_product', payload: {
        'id': product.id,
        'sellerId': product.sellerId,
        'title': product.title,
        'description': product.description,
        'price': product.price,
        'category': product.category,
        'imageUrls': product.imageUrls,
        'postedAt': product.postedAt.toIso8601String(),
      });
  }

  @override
  Future<void> deleteProduct(String id) async {
    await local.deleteProduct(id);
    // Real implementation would add a delete tombstone to sync queue
    await SyncOutbox.add(db, id: 'del_$id', type: 'marketplace_delete', payload: {'id': id});
  }

  @override
  Future<void> recordListing(Map<String, Object?> listing) async {
    final id = listing['id'] as String;
    await db.transaction((txn) async {
      await txn.insert('marketplace_listings', {...listing, 'isSynced': 0},
          conflictAlgorithm: ConflictAlgorithm.replace);
      // The product published from the same listing is queued under its own
      // id, so this one is prefixed to keep both.
      await SyncOutbox.add(txn, id: 'listing_$id', type: 'marketplace_listing', payload: listing);
    });
  }
}
