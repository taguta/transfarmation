/// How a farmer holds the land they work. Lenders and funders ask about this
/// first: in the Khula! programme, land tenure was the biggest single reason
/// farmers dropped out. Recorded here as the farmer's own statement; it is not
/// a legal finding.
enum LandTenure {
  unknown,
  customary, // communal land held under customary rights
  resettlementPermit, // offer letter or permit on resettled land
  lease,
  titleDeed,
  other;

  /// The stored name; anything unrecognised counts as not stated.
  static LandTenure parse(String? name) =>
      LandTenure.values.firstWhere((t) => t.name == name, orElse: () => unknown);

  String get label => switch (this) {
        unknown => 'Not stated',
        customary => 'Communal (customary) land',
        resettlementPermit => 'Resettlement offer letter or permit',
        lease => 'Lease',
        titleDeed => 'Title deed',
        other => 'Other',
      };
}

/// One line of the readiness checklist.
class ReadinessCheck {
  final String id;
  final String label;

  /// What the farmer can do next, in plain language.
  final String hint;
  final bool met;

  /// Required checks gate [ReadinessResult.isReady]. Optional ones are shown
  /// but never block.
  final bool required;

  const ReadinessCheck({
    required this.id,
    required this.label,
    required this.hint,
    required this.met,
    this.required = true,
  });
}

class ReadinessResult {
  final List<ReadinessCheck> checks;

  const ReadinessResult(this.checks);

  int get metCount => checks.where((c) => c.met).length;

  /// True when every required check is met.
  bool get isReady => checks.where((c) => c.required).every((c) => c.met);

  /// The first required check that is not met yet, or null when ready.
  ReadinessCheck? get nextStep {
    for (final c in checks) {
      if (c.required && !c.met) return c;
    }
    return null;
  }
}

/// A plain checklist of what a farmer has done before asking for finance.
///
/// This is not a credit score and must not be shown as one. It only reports
/// whether the farmer has set up the records a lender will ask to see. The
/// thresholds are placeholders to be tuned with pilot data and lender input.
class FarmerReadiness {
  /// Distinct calendar weeks with at least one ledger entry.
  static const int minLedgerWeeks = 4;

  /// Statement opened this many times in the last 30 days (the activation
  /// metric in the specification).
  static const int minStatementOpens = 2;

  /// Counts distinct weeks (7-day blocks since 1970-01-01) that contain at
  /// least one of [dates]. Time of day and time zone offsets are ignored.
  static int activeWeeks(Iterable<DateTime> dates) {
    final weeks = <int>{};
    for (final d in dates) {
      final day = DateTime.utc(d.year, d.month, d.day);
      final daysSinceEpoch = day.millisecondsSinceEpoch ~/
          Duration.millisecondsPerDay;
      weeks.add(daysSinceEpoch ~/ 7);
    }
    return weeks.length;
  }

  static ReadinessResult evaluate({
    required bool hasFarmProfile,
    required LandTenure tenure,
    required bool hasTenureEvidence,
    required int ledgerWeeksActive,
    required int statementOpensLast30Days,
    required bool hasFeasibilityPlan,
    required bool consentRecorded,
  }) {
    return ReadinessResult([
      ReadinessCheck(
        id: 'consent',
        label: 'Consent recorded',
        hint: 'Confirm how your information may be used.',
        met: consentRecorded,
      ),
      ReadinessCheck(
        id: 'farm_profile',
        label: 'Farm and fields recorded',
        hint: 'Add your farm, its size and your fields.',
        met: hasFarmProfile,
      ),
      ReadinessCheck(
        id: 'land_tenure',
        label: 'Land tenure stated',
        hint: 'Say how you hold the land you farm.',
        met: tenure != LandTenure.unknown,
      ),
      ReadinessCheck(
        id: 'tenure_evidence',
        label: 'Land document attached',
        hint: 'Attach a permit, lease, letter or title if you have one.',
        met: hasTenureEvidence,
        required: false,
      ),
      ReadinessCheck(
        id: 'ledger_habit',
        label: 'Ledger used over $minLedgerWeeks weeks',
        hint: 'Record your income and costs, a little each week.',
        met: ledgerWeeksActive >= minLedgerWeeks,
      ),
      ReadinessCheck(
        id: 'statement_viewed',
        label: 'Statement checked',
        hint: 'Open your statement to see what you earn, spend and owe.',
        met: statementOpensLast30Days >= minStatementOpens,
      ),
      ReadinessCheck(
        id: 'feasibility_plan',
        label: 'Plan built',
        hint: 'Build a 24-month plan for your crop.',
        met: hasFeasibilityPlan,
      ),
    ]);
  }
}
