import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../theme/app_theme.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/transport_job.dart';
import '../providers/transport_providers.dart';

/// Load board. Farmers and buyers request haulage; transporters take loads.
class TransportScreen extends ConsumerWidget {
  const TransportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _requestTransport(context, ref),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Request transport'),
        ),
        body: Column(
          children: [
            const TabBar(
              tabs: [
                Tab(text: 'Open loads'),
                Tab(text: 'My requests'),
                Tab(text: 'My hauls'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _JobList(
                    provider: openJobsProvider,
                    empty: 'No loads waiting for a transporter.',
                    mode: _Mode.take,
                  ),
                  _JobList(
                    provider: myRequestsProvider,
                    empty: 'You have not requested any transport.',
                    mode: _Mode.mine,
                  ),
                  _JobList(
                    provider: myHaulsProvider,
                    empty: 'You have not taken any loads yet.',
                    mode: _Mode.hauling,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _requestTransport(BuildContext context, WidgetRef ref) async {
    final user = ref.read(authStateProvider).value;
    if (user == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Sign in to request transport.')));
      return;
    }
    final cargo = TextEditingController();
    final quantity = TextEditingController();
    final origin = TextEditingController();
    final destination = TextEditingController();
    var pickup = DateTime.now().add(const Duration(days: 1));
    final formKey = GlobalKey<FormState>();

    String? required(String? v) => (v == null || v.trim().isEmpty) ? 'Required' : null;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Request transport'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: cargo,
                      decoration: const InputDecoration(labelText: 'What is being moved (e.g. maize)'),
                      validator: required,
                    ),
                    TextFormField(
                      controller: quantity,
                      decoration: const InputDecoration(labelText: 'Quantity (e.g. 40 bags, 2 tonnes)'),
                      validator: required,
                    ),
                    TextFormField(
                      controller: origin,
                      decoration: const InputDecoration(labelText: 'Pick up from'),
                      validator: required,
                    ),
                    TextFormField(
                      controller: destination,
                      decoration: const InputDecoration(labelText: 'Deliver to'),
                      validator: required,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(child: Text('Pickup: ${DateFormat.yMMMd().format(pickup)}')),
                        TextButton(
                          onPressed: () async {
                            final d = await showDatePicker(
                              context: ctx,
                              initialDate: pickup,
                              firstDate: DateTime.now(),
                              lastDate: DateTime.now().add(const Duration(days: 365)),
                            );
                            if (d != null) setState(() => pickup = d);
                          },
                          child: const Text('Change'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) Navigator.pop(ctx, true);
              },
              child: const Text('Post'),
            ),
          ],
        ),
      ),
    );

    final values = (
      cargo.text.trim(),
      quantity.text.trim(),
      origin.text.trim(),
      destination.text.trim(),
    );
    cargo.dispose();
    quantity.dispose();
    origin.dispose();
    destination.dispose();
    if (ok != true) return;

    await ref.read(transportRemoteProvider).post(
          requesterId: user.uid,
          requesterName: user.displayName ?? 'Farmer',
          cargo: values.$1,
          quantity: values.$2,
          origin: values.$3,
          destination: values.$4,
          pickupDate: pickup,
        );
  }
}

enum _Mode { take, mine, hauling }

class _JobList extends ConsumerWidget {
  final StreamProvider<List<TransportJob>> provider;
  final String empty;
  final _Mode mode;

  const _JobList({required this.provider, required this.empty, required this.mode});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(provider).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Could not load loads: $e')),
          data: (jobs) {
            if (jobs.isEmpty) return Center(child: Text(empty));
            return ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.lg),
              itemCount: jobs.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
              itemBuilder: (_, i) => _JobCard(job: jobs[i], mode: mode),
            );
          },
        );
  }
}

class _JobCard extends ConsumerWidget {
  final TransportJob job;
  final _Mode mode;

  const _JobCard({required this.job, required this.mode});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    final remote = ref.read(transportRemoteProvider);
    final own = user != null && job.requesterId == user.uid;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('${job.cargo} · ${job.quantity}', style: AppTextStyles.h4)),
                Chip(label: Text(job.status), visualDensity: VisualDensity.compact),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text('${job.origin}  →  ${job.destination}', style: AppTextStyles.bodyMd),
            Text(
              'Pickup ${DateFormat.yMMMd().format(job.pickupDate)} · ${job.requesterName}',
              style: AppTextStyles.caption,
            ),
            if (job.transporterName != null)
              Text('Transporter: ${job.transporterName}', style: AppTextStyles.caption),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                if (mode == _Mode.take && job.isOpen && !own && user != null)
                  FilledButton(
                    onPressed: () =>
                        remote.accept(job.id, user.uid, user.displayName ?? 'Transporter'),
                    child: const Text('Take this load'),
                  ),
                if (mode == _Mode.mine && own && job.isOpen)
                  OutlinedButton(
                    onPressed: () => remote.setStatus(job.id, 'cancelled'),
                    child: const Text('Cancel request'),
                  ),
                if (mode == _Mode.mine && own && job.isAccepted)
                  FilledButton(
                    onPressed: () => remote.setStatus(job.id, 'completed'),
                    child: const Text('Mark delivered'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
