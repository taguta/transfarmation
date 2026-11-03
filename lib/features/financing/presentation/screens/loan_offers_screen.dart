import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../theme/app_colors.dart';
import '../../../../theme/app_theme.dart';
import '../../domain/entities/loan.dart';
import '../providers/loan_providers.dart';

class LoanOffersScreen extends ConsumerWidget {
  const LoanOffersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offers = ref.watch(loanOffersProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Loan Offers'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: offers.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Error: $err')),
        data: (offersData) => offersData.isEmpty ? const _NoOffers() : Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Compare Offers',
                    style: AppTextStyles.h2.copyWith(
                      color: Palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${offersData.length} ${offersData.length == 1 ? 'offer' : 'offers'} published by lenders. Apply first, then the lender decides.',
                    style: AppTextStyles.bodyMd.copyWith(
                      color: Palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),

            // Sort bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Row(
                children: [
                  Icon(Icons.sort_rounded,
                      size: 18, color: Palette.textTertiary),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    'Sorted by lowest rate',
                    style: AppTextStyles.labelSm.copyWith(
                      color: Palette.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Offers list
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                itemCount: offersData.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(height: AppSpacing.md),
                itemBuilder: (context, i) => _OfferCard(offer: offersData[i]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  final LoanOffer offer;

  const _OfferCard({required this.offer});

  void _showDetails(BuildContext context) {
    final rows = <String, String>{
      'Lender': offer.lenderName,
      'Amount': '\$${offer.amount.toStringAsFixed(0)}',
      'Interest': '${offer.interestRate.toStringAsFixed(1)}% a year',
      'Repayment period': offer.repaymentPeriod,
      'Monthly payment': '\$${offer.monthlyPayment.toStringAsFixed(2)}',
      if ((offer.conditions ?? '').isNotEmpty) 'Conditions': offer.conditions!,
    };
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final e in rows.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 140, child: Text(e.key)),
                      Expanded(child: Text(e.value, style: const TextStyle(fontWeight: FontWeight.w600))),
                    ],
                  ),
                ),
              if (offer.isSample)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('This is a sample offer for illustration. It is not from a real lender.'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: Palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: offer.isRecommended
              ? AppColors.primary.withValues(alpha: 0.5)
              : Palette.border,
          width: offer.isRecommended ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top row: lender + badge
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Palette.primarySurface,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Center(
                  child: Text(
                    offer.lenderName.split(' ').map((w) => w[0]).take(2).join(),
                    style: AppTextStyles.labelLg.copyWith(
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      offer.lenderName,
                      style: AppTextStyles.labelLg.copyWith(
                        color: Palette.textPrimary,
                      ),
                    ),
                    if (offer.conditions != null)
                      Text(
                        offer.conditions!,
                        style: AppTextStyles.caption.copyWith(
                          color: Palette.textTertiary,
                        ),
                      ),
                  ],
                ),
              ),
              if (offer.isSample)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.xs),
                  child: Chip(
                    label: const Text('Sample'),
                    visualDensity: VisualDensity.compact,
                    backgroundColor: Palette.warningSurface,
                    side: BorderSide.none,
                    labelStyle: AppTextStyles.labelSm.copyWith(color: AppColors.warning),
                  ),
                ),
              if (offer.isRecommended)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: Palette.primarySurface,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star_rounded,
                          color: AppColors.primary, size: 14),
                      const SizedBox(width: 2),
                      Text(
                        'Best',
                        style: AppTextStyles.labelSm.copyWith(
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),

          const SizedBox(height: AppSpacing.lg),

          // Stats row
          Row(
            children: [
              _OfferStat(
                label: 'Interest',
                value: '${offer.interestRate}%',
                color: offer.interestRate <= 12
                    ? AppColors.success
                    : Palette.textPrimary,
              ),
              _OfferStat(
                label: 'Monthly',
                value: '\$${offer.monthlyPayment.toStringAsFixed(0)}',
              ),
              _OfferStat(
                label: 'Period',
                value: offer.repaymentPeriod,
              ),
              _OfferStat(
                label: 'Amount',
                value: '\$${offer.amount.toStringAsFixed(0)}',
              ),
            ],
          ),

          const SizedBox(height: AppSpacing.lg),

          // Action buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _showDetails(context),
                  child: const Text('Details'),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  // Taking up an offer starts an application that verified
                  // lenders review; nothing is agreed until a lender approves.
                  onPressed: offer.isSample ? null : () => context.push('/financing/apply'),
                  child: const Text('Apply for this'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OfferStat extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;

  const _OfferStat({
    required this.label,
    required this.value,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: Palette.textTertiary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppTextStyles.labelLg.copyWith(
              color: color ?? Palette.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _NoOffers extends StatelessWidget {
  const _NoOffers();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.local_offer_outlined, size: 48, color: Palette.textTertiary),
            const SizedBox(height: AppSpacing.md),
            Text('No lender offers yet', style: AppTextStyles.h3),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Offers appear here when verified lenders publish them. Sign in and '
              'connect to the internet to load the latest. You can still apply for a '
              'loan and let lenders review your application.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMd.copyWith(color: Palette.textSecondary),
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton(
              onPressed: () => context.go('/financing/apply'),
              child: const Text('Apply for a loan'),
            ),
          ],
        ),
      ),
    );
  }
}
