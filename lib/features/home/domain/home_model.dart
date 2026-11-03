/// The server-built summary of a farmer's money, from `users/{uid}/home/current`.
/// Amounts are whole cents so repeated adding and removing never drifts.
class HomeModel {
  final int cashInCents;
  final int cashOutCents;
  final int debtCents;
  final int activeLoans;
  final int entries;
  final int version;

  const HomeModel({
    required this.cashInCents,
    required this.cashOutCents,
    required this.debtCents,
    required this.activeLoans,
    required this.entries,
    required this.version,
  });

  double get balance => (cashInCents - cashOutCents) / 100;
  double get owed => debtCents / 100;

  /// From the Firestore document, or null if it has no `tiles` yet.
  static HomeModel? fromDoc(Map<String, dynamic> doc) {
    final tiles = doc['tiles'];
    if (tiles is! Map) return null;
    int n(Object? v) => (v as num?)?.toInt() ?? 0;
    return HomeModel(
      cashInCents: n(tiles['cashInCents']),
      cashOutCents: n(tiles['cashOutCents']),
      debtCents: n(tiles['debtCents']),
      activeLoans: n(tiles['activeLoans']),
      entries: n(tiles['entries']),
      version: n(doc['version']),
    );
  }

  factory HomeModel.fromRow(Map<String, Object?> r) => HomeModel(
    cashInCents: (r['cashInCents'] as int?) ?? 0,
    cashOutCents: (r['cashOutCents'] as int?) ?? 0,
    debtCents: (r['debtCents'] as int?) ?? 0,
    activeLoans: (r['activeLoans'] as int?) ?? 0,
    entries: (r['entries'] as int?) ?? 0,
    version: (r['version'] as int?) ?? 0,
  );
}

/// The two money figures the home screen shows, and where they came from.
class HomeFigures {
  /// Ledger balance (money in minus money out); null when there is nothing to
  /// total yet.
  final double? balance;

  /// What is still owed on active loans.
  final double owed;

  /// True when the figures are the server's, false when worked out on this phone.
  final bool fromServer;

  /// Money changes saved on this phone that the server has not confirmed yet.
  final int waiting;

  const HomeFigures({
    required this.balance,
    required this.owed,
    required this.fromServer,
    required this.waiting,
  });
}

/// Chooses which figures to show.
///
/// The phone's own figures always include changes made offline, so while any
/// change is waiting for the server they are shown. Once nothing is waiting
/// the server's summary is shown: it is the confirmed record, and it is also
/// right on a new phone before the local ledger has been restored.
HomeFigures resolveHomeFigures({
  required HomeModel? model,
  required int waitingChanges,
  required double? localBalance,
  required double localOwed,
}) {
  if (model != null && waitingChanges == 0) {
    return HomeFigures(
      balance: model.entries > 0 ? model.balance : null,
      owed: model.owed,
      fromServer: true,
      waiting: 0,
    );
  }
  return HomeFigures(
    balance: localBalance,
    owed: localOwed,
    fromServer: false,
    waiting: waitingChanges,
  );
}
