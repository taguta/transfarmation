import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/providers/data_providers.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_theme.dart';
import '../../../farm_records/domain/entities/farm.dart';
import '../../../farm_records/presentation/providers/farm_record_providers.dart';
import '../../../feasibility/presentation/providers/feasibility_providers.dart';
import '../../domain/farmer_readiness.dart';
import '../providers/readiness_providers.dart';

/// Where each unmet check can be worked on. Consent has no screen of its own.
const _actions = {
  'farm_profile': ('/farm-records', 'Open farm records'),
  'ledger_habit': ('/ledger', 'Open ledger'),
  'statement_viewed': ('/statement', 'Open statement'),
  'feasibility_plan': ('/feasibility', 'Build a plan'),
};

/// A checklist of what a farmer has set up before asking for finance.
class ReadinessScreen extends ConsumerStatefulWidget {
  const ReadinessScreen({super.key});

  @override
  ConsumerState<ReadinessScreen> createState() => _ReadinessScreenState();
}

class _ReadinessScreenState extends ConsumerState<ReadinessScreen> {
  @override
  void initState() {
    super.initState();
    // Plans saved since the last visit are not announced, so look again.
    Future.microtask(() {
      if (mounted) ref.invalidate(feasibilityPlansProvider);
    });
  }

  @override
  Widget build(BuildContext context) {
    final readiness = ref.watch(readinessProvider);
    final farms = ref.watch(farmListProvider).value ?? const <Farm>[];

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
        ),
        title: const Text('Loan readiness'),
      ),
      body: readiness.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not build the checklist: $e')),
        data: (r) {
          final required = r.checks.where((c) => c.required).length;
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Text(
                r.isReady ? 'Your records are set up' : '${r.metCount} of $required done',
                style: AppTextStyles.h2.copyWith(color: Palette.textPrimary),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                r.isReady
                    ? 'You have the records a lender is likely to ask to see.'
                    : 'Next: ${r.nextStep!.hint}',
                style: AppTextStyles.bodyMd.copyWith(color: Palette.textSecondary),
              ),
              const SizedBox(height: AppSpacing.md),
              LinearProgressIndicator(value: required == 0 ? 0 : r.metCount / required, minHeight: 8),
              const SizedBox(height: AppSpacing.lg),
              for (final c in r.checks) _CheckTile(check: c),
              if (farms.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                Text('How you hold your land', style: AppTextStyles.h4),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'This is your own statement, not a legal finding.',
                  style: AppTextStyles.caption.copyWith(color: Palette.textSecondary),
                ),
                for (final farm in farms)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.md),
                    child: DropdownButtonFormField<LandTenure>(
                      key: ValueKey('${farm.id}_${farm.landTenure.name}'),
                      initialValue: farm.landTenure,
                      isExpanded: true,
                      decoration: InputDecoration(labelText: farm.name),
                      items: [
                        for (final t in LandTenure.values)
                          DropdownMenuItem(value: t, child: Text(t.label, overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (t) => _setTenure(farm.id, t),
                    ),
                  ),
              ],
              const SizedBox(height: AppSpacing.xl),
              Text(
                'This is a checklist, not a credit score. It does not rank you, and '
                'ticking every line does not mean a loan will be approved. Lenders '
                'do not see it.',
                style: AppTextStyles.bodySm.copyWith(color: Palette.textSecondary),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _setTenure(String farmId, LandTenure? tenure) async {
    if (tenure == null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(farmRepositoryImplProvider).setLandTenure(farmId, tenure);
      ref.invalidate(farmListProvider);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not save: $e')));
    }
  }
}

class _CheckTile extends StatelessWidget {
  final ReadinessCheck check;
  const _CheckTile({required this.check});

  @override
  Widget build(BuildContext context) {
    final action = check.met ? null : _actions[check.id];
    return Card(
      child: ListTile(
        leading: Icon(
          check.met ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
          color: check.met ? AppColors.success : Palette.textTertiary,
          semanticLabel: check.met ? 'Done' : 'Not done',
        ),
        title: Text(check.label),
        subtitle: check.met
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(check.hint),
                  if (action != null)
                    TextButton(
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      onPressed: () => context.push(action.$1),
                      child: Text(action.$2),
                    ),
                ],
              ),
      ),
    );
  }
}
