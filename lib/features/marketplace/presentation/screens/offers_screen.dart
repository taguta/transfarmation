import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../theme/app_colors.dart';
import '../../../../theme/app_theme.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/offer.dart';
import '../../infrastructure/repositories/offer_repository.dart';
import '../providers/offer_providers.dart';

final _date = DateFormat.yMMMd();

/// Offers on my listings (answer them) and offers I have made (withdraw them).
class OffersScreen extends ConsumerWidget {
  const OffersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(pendingOffersCountProvider);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => context.canPop() ? context.pop() : context.go('/marketplace'),
          ),
          title: const Text('Offers'),
          bottom: TabBar(
            tabs: [
              Tab(text: pending > 0 ? 'On my listings ($pending)' : 'On my listings'),
              const Tab(text: 'My offers'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [_OfferList(seller: true), _OfferList(seller: false)],
        ),
      ),
    );
  }
}

class _OfferList extends ConsumerWidget {
  final bool seller;
  const _OfferList({required this.seller});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(seller ? sellerOffersProvider : buyerOffersProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Could not load offers: $e')),
      data: (offers) {
        if (offers.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Text(
                seller
                    ? 'No offers yet. When a buyer makes an offer on one of your listings it appears here.'
                    : 'You have not made any offers. Open a listing in the marketplace and tap "Make an offer".',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMd.copyWith(color: Palette.textSecondary),
              ),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(AppSpacing.lg),
          itemCount: offers.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
          itemBuilder: (context, i) => _OfferCard(offer: offers[i], seller: seller),
        );
      },
    );
  }
}

class _OfferCard extends ConsumerWidget {
  final Offer offer;
  final bool seller;
  const _OfferCard({required this.offer, required this.seller});

  Future<void> _act(BuildContext context, WidgetRef ref, Future<void> Function(OfferRepository r, String me) action) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action(ref.read(offerRepositoryProvider), ref.read(activeFarmerIdProvider));
      ref.invalidate(sellerOffersProvider);
      ref.invalidate(buyerOffersProvider);
    } on OfferException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Color get _color => switch (offer.status) {
    OfferStatus.accepted => AppColors.success,
    OfferStatus.declined => AppColors.error,
    OfferStatus.withdrawn => Palette.textTertiary,
    OfferStatus.pending => AppColors.warning,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final diff = offer.percentFromListed;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: Palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: Palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(offer.productTitle, style: AppTextStyles.labelLg)),
              Text(offer.status.label,
                  style: AppTextStyles.labelSm.copyWith(color: _color, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            seller ? 'From ${offer.buyerName}' : 'Your offer',
            style: AppTextStyles.bodySm.copyWith(color: Palette.textSecondary),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '\$${offer.offeredPrice.toStringAsFixed(2)} offered  |  listed at \$${offer.listedPrice.toStringAsFixed(2)}'
            '${offer.listedPrice > 0 ? '  (${diff >= 0 ? '+' : ''}${diff.toStringAsFixed(0)}%)' : ''}',
            style: AppTextStyles.bodyMd,
          ),
          if (offer.message.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('"${offer.message}"', style: AppTextStyles.bodySm.copyWith(fontStyle: FontStyle.italic)),
          ],
          const SizedBox(height: 4),
          Text(
            _date.format(offer.createdAt.toLocal()) + (offer.isSynced ? '' : '  |  waiting to send'),
            style: AppTextStyles.caption.copyWith(color: Palette.textTertiary),
          ),
          if (offer.isPending) ...[
            const SizedBox(height: AppSpacing.sm),
            if (seller)
              Row(
                children: [
                  FilledButton(
                    onPressed: () => _act(context, ref, (r, me) => r.respond(offer.id, sellerId: me, accept: true)),
                    child: const Text('Accept'),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  OutlinedButton(
                    onPressed: () => _act(context, ref, (r, me) => r.respond(offer.id, sellerId: me, accept: false)),
                    child: const Text('Decline'),
                  ),
                ],
              )
            else
              OutlinedButton(
                onPressed: () => _act(context, ref, (r, me) => r.withdraw(offer.id, buyerId: me)),
                child: const Text('Withdraw offer'),
              ),
          ],
          if (offer.status == OfferStatus.accepted) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Agreed. Arrange payment and delivery directly. Transfarmation does not hold the money.',
              style: AppTextStyles.caption.copyWith(color: Palette.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}
