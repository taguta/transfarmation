import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/data_providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/offer.dart';
import '../../infrastructure/repositories/offer_repository.dart';

final offerRepositoryProvider = Provider<OfferRepository>((ref) {
  return OfferRepository(ref.watch(databaseProvider));
});

/// Offers on the signed-in farmer's own listings.
final sellerOffersProvider = FutureProvider<List<Offer>>((ref) {
  ref.watch(syncTickProvider);
  return ref.watch(offerRepositoryProvider).forSeller(ref.watch(activeFarmerIdProvider));
});

/// Offers the signed-in farmer has made on other people's listings.
final buyerOffersProvider = FutureProvider<List<Offer>>((ref) {
  ref.watch(syncTickProvider);
  return ref.watch(offerRepositoryProvider).forBuyer(ref.watch(activeFarmerIdProvider));
});

/// How many offers are waiting for the seller's answer.
final pendingOffersCountProvider = Provider<int>((ref) {
  final offers = ref.watch(sellerOffersProvider).value ?? const <Offer>[];
  return offers.where((o) => o.isPending).length;
});
