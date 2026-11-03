import '../entities/product.dart';

abstract class MarketplaceRepository {
  Future<List<Product>> getProducts({String? category});
  Future<Product> getProductById(String id);
  Future<void> listProduct(Product product);
  Future<void> deleteProduct(String id);

  /// Saves the farmer's own listing (quantity, unit price, location) on the
  /// phone and queues it for the cloud.
  Future<void> recordListing(Map<String, Object?> listing);
}
