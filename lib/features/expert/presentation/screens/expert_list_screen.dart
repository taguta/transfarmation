import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../theme/app_colors.dart';
import '../../../../theme/app_theme.dart';
import '../../domain/entities/expert_entity.dart';
import '../providers/expert_providers.dart';

class ExpertListScreen extends ConsumerStatefulWidget {
  const ExpertListScreen({super.key});

  @override
  ConsumerState<ExpertListScreen> createState() => _ExpertListScreenState();
}

class _ExpertListScreenState extends ConsumerState<ExpertListScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final expertsAsync = ref.watch(expertsProvider(null));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ask an Expert'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The real way to reach a person: check the problem, then ask an agronomist.
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 0),
            child: _CropCheckBanner(onTap: () => context.go('/diagnosis')),
          ),
          const SizedBox(height: AppSpacing.xl),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: TextField(
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Search specialists...',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: Palette.surfaceElevated,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Text(
              'Registered specialists',
              style: AppTextStyles.labelMd.copyWith(color: Palette.textTertiary),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          Expanded(
            child: expertsAsync.when(
              data: (all) {
                final experts = _query.isEmpty
                    ? all
                    : all
                        .where((e) =>
                            e.name.toLowerCase().contains(_query) ||
                            e.specialization.toLowerCase().contains(_query))
                        .toList();
                if (experts.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Text(
                        all.isEmpty
                            ? 'No specialists are registered yet.'
                            : 'No specialists match your search.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodyMd.copyWith(color: Palette.textSecondary),
                      ),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                  itemCount: experts.length,
                  separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, index) {
                    final expert = experts[index];
                    return _ExpertCard(
                      name: expert.name,
                      specialty: expert.specialization,
                      rating: expert.rating,
                      isOnline: expert.isAvailable,
                      onTap: () => _showExpert(context, expert),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, st) => Center(child: Text('Error loading specialists: $e')),
            ),
          ),
        ],
      ),
    );
  }

  void _showExpert(BuildContext context, ExpertEntity expert) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(expert.name, style: AppTextStyles.h3),
            const SizedBox(height: AppSpacing.xs),
            Text(expert.specialization, style: AppTextStyles.bodyMd),
            const SizedBox(height: AppSpacing.sm),
            Text(
              '${expert.rating > 0 ? 'Rating ${expert.rating.toStringAsFixed(1)} from ${expert.reviewsCount} reviews' : 'No ratings yet'}'
              '${expert.consultationFee > 0 ? '  |  Fee \$${expert.consultationFee.toStringAsFixed(0)}' : ''}',
              style: AppTextStyles.bodySm.copyWith(color: Palette.textSecondary),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Messaging a specialist directly is not available yet. To get a person to look '
              'at a crop or animal problem, run a Crop Check and tap "Ask an agronomist".',
              style: AppTextStyles.bodyMd,
            ),
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  context.go('/diagnosis');
                },
                icon: const Icon(Icons.document_scanner_rounded),
                label: const Text('Start a Crop Check'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExpertCard extends StatelessWidget {
  final String name;
  final String specialty;
  final double rating;
  final bool isOnline;
  final VoidCallback onTap;

  const _ExpertCard({
    required this.name,
    required this.specialty,
    required this.rating,
    required this.isOnline,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: Palette.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: Palette.border),
        ),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: AppColors.advisory.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  name.split(' ').where((w) => w.isNotEmpty).map((w) => w[0]).take(2).join(),
                  style: AppTextStyles.labelLg.copyWith(
                    color: AppColors.advisory,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          style: AppTextStyles.labelLg.copyWith(
                            color: Palette.textPrimary,
                          ),
                        ),
                      ),
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: isOnline ? AppColors.success : Palette.textTertiary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    specialty,
                    style: AppTextStyles.bodySm.copyWith(
                      color: Palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      const Icon(Icons.star_rounded,
                          color: AppColors.accent, size: 14),
                      const SizedBox(width: 2),
                      Text(
                        rating > 0 ? rating.toStringAsFixed(1) : 'No ratings yet',
                        style: AppTextStyles.labelSm.copyWith(
                          color: Palette.textPrimary,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Text(
                        isOnline ? 'Available' : 'Offline',
                        style: AppTextStyles.caption.copyWith(
                          color: isOnline ? AppColors.success : Palette.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: Palette.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

class _CropCheckBanner extends StatelessWidget {
  final VoidCallback onTap;
  const _CropCheckBanner({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.xl),
        decoration: BoxDecoration(
          color: Palette.primarySurface,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: Border.all(color: Palette.border),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              child: const Icon(Icons.document_scanner_rounded, color: AppColors.primary, size: 32),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Crop or animal problem?', style: AppTextStyles.h3.copyWith(color: Palette.textPrimary)),
                  const SizedBox(height: 4),
                  Text(
                    'Tick the signs you see for likely causes, then ask an agronomist to review it.',
                    style: AppTextStyles.bodySm.copyWith(color: Palette.textSecondary),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, color: AppColors.primary, size: 16),
          ],
        ),
      ),
    );
  }
}
