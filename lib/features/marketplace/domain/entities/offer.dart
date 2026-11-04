enum OfferStatus {
  pending,
  accepted,
  declined,
  withdrawn;

  static OfferStatus parse(String? s) =>
      OfferStatus.values.firstWhere((e) => e.name == s, orElse: () => OfferStatus.pending);

  String get label => switch (this) {
    OfferStatus.pending => 'Waiting for the seller',
    OfferStatus.accepted => 'Accepted',
    OfferStatus.declined => 'Declined',
    OfferStatus.withdrawn => 'Withdrawn',
  };
}

/// A buyer's offer on a produce listing. An accepted offer records that the two
/// sides agreed a price. It does not move money or arrange delivery: they do
/// that between themselves.
class Offer {
  final String id;
  final String productId;
  final String productTitle;
  final String sellerId;
  final String buyerId;
  final String buyerName;

  /// The price on the listing when the offer was made, and the price offered
  /// (both in the listing's own unit).
  final double listedPrice;
  final double offeredPrice;
  final String message;
  final OfferStatus status;
  final DateTime createdAt;
  final DateTime? respondedAt;
  final bool isSynced;

  const Offer({
    required this.id,
    required this.productId,
    required this.productTitle,
    required this.sellerId,
    required this.buyerId,
    required this.buyerName,
    required this.listedPrice,
    required this.offeredPrice,
    this.message = '',
    this.status = OfferStatus.pending,
    required this.createdAt,
    this.respondedAt,
    this.isSynced = false,
  });

  static const maxPrice = 1000000.0;
  static const maxMessage = 300;

  bool get isPending => status == OfferStatus.pending;

  /// How far the offer is from the listed price, as a percentage (negative is below).
  double get percentFromListed => listedPrice > 0 ? (offeredPrice - listedPrice) / listedPrice * 100 : 0;

  /// A plain-words reason an offer cannot be sent, or null when it is fine.
  static String? check({required double? price, required String message}) {
    if (price == null || price <= 0) return 'Enter the price you are offering, above 0.';
    if (price > maxPrice) return 'That price is too high. Check the amount.';
    if (message.trim().length > maxMessage) return 'Keep the message under $maxMessage characters.';
    return null;
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'productId': productId,
    'productTitle': productTitle,
    'sellerId': sellerId,
    'buyerId': buyerId,
    'buyerName': buyerName,
    'listedPrice': listedPrice,
    'offeredPrice': offeredPrice,
    'message': message,
    'status': status.name,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'respondedAt': respondedAt?.toUtc().toIso8601String(),
  };

  static Offer fromMap(Map<String, Object?> r) => Offer(
    id: r['id'] as String,
    productId: r['productId'] as String? ?? '',
    productTitle: r['productTitle'] as String? ?? '',
    sellerId: r['sellerId'] as String? ?? '',
    buyerId: r['buyerId'] as String? ?? '',
    buyerName: r['buyerName'] as String? ?? '',
    listedPrice: (r['listedPrice'] as num?)?.toDouble() ?? 0,
    offeredPrice: (r['offeredPrice'] as num?)?.toDouble() ?? 0,
    message: r['message'] as String? ?? '',
    status: OfferStatus.parse(r['status'] as String?),
    createdAt: DateTime.tryParse(r['createdAt'] as String? ?? '') ?? DateTime.now(),
    respondedAt: r['respondedAt'] == null ? null : DateTime.tryParse(r['respondedAt'] as String),
    isSynced: (r['isSynced'] as int? ?? 0) == 1,
  );
}
