import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/responsive.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_theme.dart';
import '../../domain/entities/farm_input.dart';
import '../providers/input_providers.dart';

class InputMarketplaceScreen extends ConsumerStatefulWidget {
  const InputMarketplaceScreen({super.key});

  @override
  ConsumerState<InputMarketplaceScreen> createState() =>
      _InputMarketplaceScreenState();
}

class _InputMarketplaceScreenState
    extends ConsumerState<InputMarketplaceScreen> {
  String _selectedCategory = 'all';

  static const _categories = [
    ('all', 'All', Icons.grid_view_rounded),
    ('seeds', 'Seeds', Icons.grass_rounded),
    ('fertilizer', 'Fertilizer', Icons.science_rounded),
    ('chemicals', 'Chemicals', Icons.sanitizer_rounded),
    ('equipment', 'Equipment', Icons.construction_rounded),
    ('feed', 'Feed', Icons.restaurant_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final inputs = ref.watch(inputCategoryProvider(_selectedCategory));
    final padding = context.pagePadding;

    return Scaffold(
      body: SafeArea(
        child: ResponsiveCenter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.all(padding),
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Farm Inputs',
                              style: AppTextStyles.h1.copyWith(
                                color: Palette.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Seeds, fertilizer, chemicals & equipment',
                              style: AppTextStyles.bodyMd.copyWith(
                                color: Palette.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.receipt_long_rounded),
                        tooltip: 'Subsidies',
                        onPressed: () => context.push('/inputs/subsidies'),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Category chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Row(
                children:
                    _categories.map((c) {
                      final isSelected = _selectedCategory == c.$1;
                      return Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.sm),
                        child: FilterChip(
                          selected: isSelected,
                          label: Text(c.$2),
                          avatar: Icon(c.$3, size: 16),
                          onSelected:
                              (_) => setState(() => _selectedCategory = c.$1),
                          selectedColor: Palette.primarySurface,
                          checkmarkColor: AppColors.primary,
                        ),
                      );
                    }).toList(),
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Buying tip (fixed advice, not a personalised recommendation)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: Palette.accentSurface,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(color: AppColors.accent.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.verified_user_rounded, color: AppColors.accent),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Buying tip', style: AppTextStyles.labelMd.copyWith(color: AppColors.accent)),
                          Text('Buy only registered seed and agrochemicals, and check the batch number and expiry date on the label.', style: AppTextStyles.caption.copyWith(color: Palette.textPrimary)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // AR and Anti-counterfeit actions
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                         ScaffoldMessenger.of(context).showSnackBar(
                           const SnackBar(content: Text('Plot measurement is not available yet.')),
                         );
                      },
                      icon: const Icon(Icons.view_in_ar_rounded, size: 18),
                      label: const Text('AR Measure'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                         ScaffoldMessenger.of(context).showSnackBar(
                           const SnackBar(content: Text('Product verification scanning is not available yet.')),
                         );
                      },
                      icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                      label: const Text('Verify Auth'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Product list
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                itemCount: inputs.length,
                itemBuilder: (context, i) => _InputCard(input: inputs[i]),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

class _InputCard extends StatelessWidget {
  final FarmInput input;
  const _InputCard({required this.input});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Container(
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
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _categoryColor(
                      input.category,
                    ).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(
                    _categoryIcon(input.category),
                    color: _categoryColor(input.category),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        input.name,
                        style: AppTextStyles.labelLg.copyWith(
                          color: Palette.textPrimary,
                        ),
                      ),
                      Text(
                        input.supplier,
                        style: AppTextStyles.bodySm.copyWith(
                          color: Palette.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (input.isVerified)
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Palette.successSurface,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.verified_rounded,
                      size: 16,
                      color: AppColors.success,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              input.description,
              style: AppTextStyles.bodySm.copyWith(
                color: Palette.textSecondary,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Text(
                  '\$${input.price.toStringAsFixed(2)}',
                  style: AppTextStyles.h3.copyWith(color: AppColors.primary),
                ),
                Text(
                  ' / ${input.unit}',
                  style: AppTextStyles.bodySm.copyWith(
                    color: Palette.textTertiary,
                  ),
                ),
                const Spacer(),
                if (input.bulkPrice != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Palette.accentSurface,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Text(
                      'Bulk: \$${input.bulkPrice!.toStringAsFixed(2)} (${input.bulkMinQuantity}+)',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                if (!input.inStock)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Palette.errorSurface,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Text(
                      'Out of Stock',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: input.inStock ? () {} : null,
                    icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                    label: const Text('Add to Cart'),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                if (input.bulkPrice != null)
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: input.inStock ? () {} : null,
                      icon: const Icon(Icons.group_rounded, size: 18),
                      label: const Text('Group Buy'),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _categoryColor(String cat) => switch (cat) {
    'seeds' => AppColors.primary,
    'fertilizer' => AppColors.accent,
    'chemicals' => AppColors.warning,
    'equipment' => AppColors.secondary,
    'feed' => AppColors.marketplace,
    _ => AppColors.info,
  };

  IconData _categoryIcon(String cat) => switch (cat) {
    'seeds' => Icons.grass_rounded,
    'fertilizer' => Icons.science_rounded,
    'chemicals' => Icons.sanitizer_rounded,
    'equipment' => Icons.construction_rounded,
    'feed' => Icons.restaurant_rounded,
    _ => Icons.inventory_2_rounded,
  };
}
