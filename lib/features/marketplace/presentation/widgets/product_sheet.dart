import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../theme/app_colors.dart';
import '../../../../theme/app_theme.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/offer.dart';
import '../../domain/entities/product.dart';
import '../../infrastructure/repositories/offer_repository.dart';
import '../providers/offer_providers.dart';

/// A listing in full, with "Make an offer" for everyone except its seller.
Future<void> showProductSheet(BuildContext context, WidgetRef ref, Product product) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: _ProductBody(product: product, ref: ref),
    ),
  );
}

class _ProductBody extends StatefulWidget {
  final Product product;
  final WidgetRef ref;
  const _ProductBody({required this.product, required this.ref});

  @override
  State<_ProductBody> createState() => _ProductBodyState();
}

class _ProductBodyState extends State<_ProductBody> {
  final _price = TextEditingController();
  final _message = TextEditingController();
  bool _offering = false;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _price.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final ref = widget.ref;
    final me = ref.read(activeFarmerIdProvider);
    final name = ref.read(authStateProvider).value?.displayName ?? '';
    final price = double.tryParse(_price.text.trim().replaceAll(',', '.'));
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref.read(offerRepositoryProvider).makeOffer(
        product: widget.product,
        buyerId: me,
        buyerName: name,
        price: price,
        message: _message.text,
      );
      ref.invalidate(buyerOffersProvider);
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Offer saved. It is sent to the seller when you are online.')),
      );
    } on OfferException catch (e) {
      setState(() {
        _sending = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final me = widget.ref.watch(activeFarmerIdProvider);
    final mine = p.sellerId == me;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(p.title, style: AppTextStyles.h2),
          const SizedBox(height: 2),
          Text(
            '\$${p.price.toStringAsFixed(2)}  |  ${p.category}${mine ? '  |  Your listing' : ''}',
            style: AppTextStyles.labelLg.copyWith(color: AppColors.primary),
          ),
          if (p.description.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(p.description, style: AppTextStyles.bodyMd),
          ],
          const SizedBox(height: AppSpacing.lg),
          if (mine)
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                context.go('/marketplace/offers');
              },
              icon: const Icon(Icons.local_offer_rounded),
              label: const Text('See offers on my listings'),
            )
          else if (!_offering)
            FilledButton.icon(
              onPressed: () => setState(() => _offering = true),
              icon: const Icon(Icons.local_offer_rounded),
              label: const Text('Make an offer'),
            )
          else ...[
            TextField(
              controller: _price,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Your price (same unit as the listing)',
                prefixText: '\$ ',
                helperText: 'Listed at \$${p.price.toStringAsFixed(2)}',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _message,
              maxLength: Offer.maxMessage,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Message to the seller (optional)'),
            ),
            if (_error != null)
              Text(_error!, style: AppTextStyles.bodySm.copyWith(color: AppColors.error)),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'The seller can accept or decline. Accepting records that you agreed a price. '
              'It does not move money or arrange delivery: you sort that out between you.',
              style: AppTextStyles.caption.copyWith(color: Palette.textTertiary),
            ),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _sending ? null : _send,
                child: const Text('Send offer'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
