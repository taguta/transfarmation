import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/data_providers.dart';
import '../../../../theme/app_theme.dart';
import '../../../advisory/presentation/screens/expert_application_view.dart';
import '../../../shell/presentation/providers/party_access_provider.dart';

/// Read-only regional statistics for verified government users. The documents
/// are built by Cloud Functions from anonymised data; clients cannot write them.
final regionalStatsProvider =
    StreamProvider<List<Map<String, dynamic>>>((ref) {
  return ref
      .watch(firestoreProvider)
      .collection('regional_stats')
      .snapshots()
      .map((s) => [for (final d in s.docs) d.data()]);
});

class GovernmentDeskScreen extends ConsumerWidget {
  const GovernmentDeskScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Wait for the verification lookup, or the application form flashes up
    // for people who are already verified.
    final lookup = ref.watch(verifiedProfessionProvider);
    if (lookup.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final access = ref.watch(partyAccessProvider('Government'));
    if (access != PartyAccess.verified) {
      return const ExpertApplicationView(
        professions: ['Government'],
        title: 'Government access',
        blurb: 'Regional statistics are limited to verified government and '
            'regulatory staff. Send your details and the team will check them.',
      );
    }

    return ref.watch(regionalStatsProvider).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Could not load statistics: $e')),
          data: (stats) {
            if (stats.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.xxl),
                  child: Text(
                    'No regional statistics yet. They appear here once the '
                    'server has built them.',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.lg),
              itemCount: stats.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
              itemBuilder: (_, i) {
                final s = stats[i];
                return Card(
                  child: ListTile(
                    title: Text('${s['title'] ?? 'Statistic'}', style: AppTextStyles.h4),
                    subtitle: Text('${s['note'] ?? ''}'),
                    trailing: Text('${s['value'] ?? ''}', style: AppTextStyles.h3),
                  ),
                );
              },
            );
          },
        );
  }
}
