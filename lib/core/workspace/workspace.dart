import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/app_prefs.dart';

class WorkspaceAction {
  final String label;
  final IconData icon;
  final String route;
  const WorkspaceAction(this.label, this.icon, this.route);
}

/// A "lens" on the shared data core: the tools and metrics one role needs.
/// Adding a workspace is configuration, not a new app.
class Workspace {
  final String role;
  final String name;
  final String tagline;
  final IconData icon;
  final List<WorkspaceAction> actions;

  /// How the party is named in the sidebar ("Bank / Lender"); defaults to [role].
  final String? partyLabel;

  /// Professions an admin must have verified (verified_experts/{uid}) before
  /// this party's tools open. Null means anyone may use it. The Firestore
  /// rules enforce the same thing; this only decides what the UI offers.
  final List<String>? verifiedProfessions;

  /// Where a not-yet-verified person is sent: that desk shows the application.
  bool get needsVerification => verifiedProfessions != null;

  const Workspace({
    required this.role,
    required this.name,
    required this.tagline,
    required this.icon,
    required this.actions,
    this.partyLabel,
    this.verifiedProfessions,
  });

  String get party => partyLabel ?? role;
}

const workspaces = <String, Workspace>{
  'Farmer': Workspace(
    role: 'Farmer',
    name: 'My Farm',
    tagline: 'Plan, record, borrow and sell',
    icon: Icons.agriculture_rounded,
    actions: [
      WorkspaceAction('Feasibility\nPlan', Icons.request_quote_rounded, '/feasibility'),
      WorkspaceAction('Farm\nLedger', Icons.menu_book_rounded, '/ledger'),
      WorkspaceAction('My\nStatement', Icons.receipt_long_rounded, '/statement'),
      WorkspaceAction('Apply\nLoan', Icons.add_card_rounded, '/financing/apply'),
      WorkspaceAction('Sell\nProduce', Icons.sell_rounded, '/marketplace/sell'),
      WorkspaceAction('My\nFarm', Icons.landscape_rounded, '/farm-records'),
      WorkspaceAction('Crop\nCheck', Icons.document_scanner_rounded, '/diagnosis'),
      WorkspaceAction('Ask\nExpert', Icons.support_agent_rounded, '/expert'),
      WorkspaceAction('Weather\nAlerts', Icons.cloud_rounded, '/weather'),
      WorkspaceAction('Market\nPrices', Icons.trending_up_rounded, '/market-prices'),
      WorkspaceAction('Contracts', Icons.handshake_rounded, '/contracts'),
      WorkspaceAction('Farm\nInputs', Icons.store_rounded, '/inputs'),
      WorkspaceAction('Savings\nGroups', Icons.group_rounded, '/savings'),
      WorkspaceAction('Group\nBuying', Icons.shopping_cart_rounded, '/group-buying'),
      WorkspaceAction('Labour', Icons.engineering_rounded, '/labor-management'),
      WorkspaceAction('Transport', Icons.local_shipping_rounded, '/transport'),
      WorkspaceAction('Loan\nReadiness', Icons.checklist_rounded, '/readiness'),
      WorkspaceAction('Traceability', Icons.qr_code_2_rounded, '/traceability'),
      WorkspaceAction('Knowledge\nBase', Icons.menu_book_outlined, '/knowledge'),
    ],
  ),
  'Lender': Workspace(
    role: 'Lender',
    partyLabel: 'Bank / Lender',
    verifiedProfessions: ['Lender'],
    name: 'Credit Desk',
    tagline: 'Loan book, repayments and risk',
    icon: Icons.account_balance_rounded,
    actions: [
      WorkspaceAction('Credit\nDesk', Icons.fact_check_rounded, '/credit-desk'),
      WorkspaceAction('Loan\nBook', Icons.account_balance_wallet_rounded, '/financing'),
      WorkspaceAction('Loan\nOffers', Icons.local_offer_rounded, '/financing/offers'),
      WorkspaceAction('Repayments', Icons.payments_rounded, '/financing/repayments'),
      WorkspaceAction('Market\nPrices', Icons.trending_up_rounded, '/market-prices'),
      WorkspaceAction('Weather\nRisk', Icons.cloud_rounded, '/weather'),
      WorkspaceAction('Alerts', Icons.notifications_rounded, '/notifications'),
    ],
  ),
  'Buyer': Workspace(
    role: 'Buyer',
    name: 'Buyer Portal',
    tagline: 'Source, contract and trace produce',
    icon: Icons.storefront_rounded,
    actions: [
      WorkspaceAction('Browse\nProduce', Icons.storefront_rounded, '/marketplace'),
      WorkspaceAction('Contracts', Icons.handshake_rounded, '/contracts'),
      WorkspaceAction('Transport', Icons.local_shipping_rounded, '/transport'),
      WorkspaceAction('Market\nPrices', Icons.trending_up_rounded, '/market-prices'),
      WorkspaceAction('Traceability', Icons.qr_code_2_rounded, '/traceability'),
      WorkspaceAction('Group\nBuying', Icons.shopping_cart_rounded, '/group-buying'),
      WorkspaceAction('Alerts', Icons.notifications_rounded, '/notifications'),
    ],
  ),
  'Expert': Workspace(
    role: 'Expert',
    partyLabel: 'Expert / Vet',
    verifiedProfessions: ['Agronomist', 'Veterinarian', 'Extension Officer'],
    name: 'Advisory Desk',
    tagline: 'Advise farmers at scale',
    icon: Icons.science_rounded,
    actions: [
      WorkspaceAction('Farmer\nChats', Icons.support_agent_rounded, '/expert'),
      WorkspaceAction('Crop\nCheck', Icons.document_scanner_rounded, '/diagnosis'),
      WorkspaceAction('Knowledge\nBase', Icons.menu_book_outlined, '/knowledge'),
      WorkspaceAction('Community', Icons.forum_rounded, '/community'),
      WorkspaceAction('Weather\nAlerts', Icons.cloud_rounded, '/weather'),
      WorkspaceAction('Alerts', Icons.notifications_rounded, '/notifications'),
    ],
  ),
  'Transporter': Workspace(
    role: 'Transporter',
    name: 'Transport Desk',
    tagline: 'Find loads and move produce',
    icon: Icons.local_shipping_rounded,
    actions: [
      WorkspaceAction('Load\nBoard', Icons.local_shipping_rounded, '/transport'),
      WorkspaceAction('Market\nPrices', Icons.trending_up_rounded, '/market-prices'),
      WorkspaceAction('Weather\nAlerts', Icons.cloud_rounded, '/weather'),
      WorkspaceAction('Alerts', Icons.notifications_rounded, '/notifications'),
    ],
  ),
  'Government': Workspace(
    role: 'Government',
    verifiedProfessions: ['Government'],
    name: 'Government Desk',
    tagline: 'Regional statistics and oversight',
    icon: Icons.account_balance_rounded,
    actions: [
      WorkspaceAction('Regional\nStats', Icons.insights_rounded, '/gov-desk'),
      WorkspaceAction('Market\nPrices', Icons.trending_up_rounded, '/market-prices'),
      WorkspaceAction('Weather\nAlerts', Icons.cloud_rounded, '/weather'),
      WorkspaceAction('Community', Icons.forum_rounded, '/community'),
      WorkspaceAction('Alerts', Icons.notifications_rounded, '/notifications'),
    ],
  ),
  'Contractor': Workspace(
    role: 'Contractor',
    name: 'Contractor Desk',
    tagline: 'Contracts, labour and deliveries',
    icon: Icons.engineering_rounded,
    actions: [
      WorkspaceAction('Contracts', Icons.handshake_rounded, '/contracts'),
      WorkspaceAction('Labour', Icons.engineering_rounded, '/labor-management'),
      WorkspaceAction('Traceability', Icons.qr_code_2_rounded, '/traceability'),
      WorkspaceAction('Market\nPrices', Icons.trending_up_rounded, '/market-prices'),
      WorkspaceAction('Alerts', Icons.notifications_rounded, '/notifications'),
    ],
  ),
  'Supplier': Workspace(
    role: 'Supplier',
    partyLabel: 'Input Supplier',
    name: 'Supplier Hub',
    tagline: 'Seed, feed, chemicals and equipment',
    icon: Icons.store_rounded,
    actions: [
      WorkspaceAction('Farm\nInputs', Icons.store_rounded, '/inputs'),
      WorkspaceAction('Subsidies', Icons.volunteer_activism_rounded, '/inputs/subsidies'),
      WorkspaceAction('Group\nBuying', Icons.shopping_cart_rounded, '/group-buying'),
      WorkspaceAction('Market\nPrices', Icons.trending_up_rounded, '/market-prices'),
      WorkspaceAction('Alerts', Icons.notifications_rounded, '/notifications'),
    ],
  ),
  'Cooperative': Workspace(
    role: 'Cooperative',
    partyLabel: 'Cooperative / Group',
    name: 'Cooperative Hub',
    tagline: 'Savings, pooled buying and community',
    icon: Icons.groups_rounded,
    actions: [
      WorkspaceAction('Savings\nGroups', Icons.group_rounded, '/savings'),
      WorkspaceAction('Group\nBuying', Icons.shopping_cart_rounded, '/group-buying'),
      WorkspaceAction('Community', Icons.forum_rounded, '/community'),
      WorkspaceAction('Contracts', Icons.handshake_rounded, '/contracts'),
      WorkspaceAction('Alerts', Icons.notifications_rounded, '/notifications'),
    ],
  ),
};

class WorkspaceState {
  final List<String> roles;
  final String active;
  const WorkspaceState(this.roles, this.active);

  Workspace get current => workspaces[active] ?? workspaces['Farmer']!;
}

/// One identity, many roles: the user holds a set of roles and switches the
/// active workspace without signing out. Persisted on the device.
class WorkspaceNotifier extends Notifier<WorkspaceState> {
  @override
  WorkspaceState build() {
    _load();
    return const WorkspaceState(['Farmer'], 'Farmer');
  }

  Future<void> _load() async {
    final roles = await AppPrefs.roles;
    final active = await AppPrefs.role;
    // The app's providers are rebuilt when a person signs out; do not write
    // into a notifier that has already been thrown away.
    if (!ref.mounted) return;
    final valid = roles.where(workspaces.containsKey).toList();
    if (valid.isEmpty) valid.add('Farmer');
    state = WorkspaceState(valid, valid.contains(active) ? active : valid.first);
  }

  Future<void> switchTo(String role) async {
    if (!state.roles.contains(role)) return;
    state = WorkspaceState(state.roles, role);
    await AppPrefs.setRole(role);
  }

  Future<void> addRole(String role) async {
    if (!workspaces.containsKey(role) || state.roles.contains(role)) return;
    final roles = [...state.roles, role];
    state = WorkspaceState(roles, role);
    await AppPrefs.setRoles(roles);
    await AppPrefs.setRole(role);
  }
}

final workspaceProvider =
    NotifierProvider<WorkspaceNotifier, WorkspaceState>(WorkspaceNotifier.new);
