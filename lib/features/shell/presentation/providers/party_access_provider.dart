import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/workspace/workspace.dart';
import '../../../advisory/presentation/providers/advisory_providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';

/// Whether the signed-in person may use a party's tools.
enum PartyAccess {
  /// No verification needed (Farmer, Buyer, Contractor ...).
  open,

  /// Verified by an admin.
  verified,

  /// Applied; waiting for an admin.
  pending,

  /// Application was turned down; they can apply again.
  rejected,

  /// Needs verification and has not applied.
  apply,
}

/// The admin-written verification (profession) for the signed-in user.
/// Recomputed when their application changes, so approval shows at once.
final verifiedProfessionProvider = FutureProvider<String?>((ref) async {
  ref.watch(myApplicationProvider);
  final uid = ref.watch(currentFarmerIdProvider);
  if (uid == null) return null;
  final v = await ref.watch(advisoryRemoteProvider).verification(uid);
  return v?['profession'] as String?;
});

final partyAccessProvider = Provider.family<PartyAccess, String>((ref, role) {
  final gate = workspaces[role]?.verifiedProfessions;
  if (gate == null) return PartyAccess.open;

  final profession = ref.watch(verifiedProfessionProvider).value;
  if (profession != null && gate.contains(profession)) return PartyAccess.verified;

  final app = ref.watch(myApplicationProvider).value;
  if (app != null && gate.contains(app.profession)) {
    if (app.isPending) return PartyAccess.pending;
    if (app.isRejected) return PartyAccess.rejected;
  }
  return PartyAccess.apply;
});
