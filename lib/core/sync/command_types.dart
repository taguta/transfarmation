/// Whether money records go to the server as commands (processed by the
/// `processCommand` Cloud Function) or are written straight to their
/// Firestore documents by the phone.
///
/// Commands need the Firebase Blaze plan, because Cloud Functions do. While
/// this is false, the phone writes the documents itself and Firestore security
/// rules are the only check. To turn commands on again: upgrade the plan,
/// deploy the functions, put the command-only rules back, then set this to true.
const bool kServerCommands = false;

/// Queue item types that are sent to the server as commands, not as documents
/// written straight into a collection.
///
/// A command is a request: the `processCommand` Cloud Function validates it,
/// writes the money record itself, and reports `applied` or `rejected` back
/// on the command. See `functions/src/index.ts`.
const Map<String, String> commandTypeFor = {
  'ledger_entry': 'ledger.add',
  'ledger_void': 'ledger.void',
  // Queued by older versions of the app; the server voids instead of deleting.
  'ledger_delete': 'ledger.void',
  'loan_payment': 'loan.payment',
  'savings_transaction': 'savings.contribution',
  // Asks the server to enrol the signed-in farmer in a savings group.
  'savings_group_join': 'savings.join',
  // Asks the server to build the home summary from the farmer's history.
  'home_rebuild': 'home.rebuild',
};

bool isCommandType(String queueType) => kServerCommands && commandTypeFor.containsKey(queueType);

/// Payload fields the server decides for itself, so the phone never sends them.
const Set<String> serverOwnedFields = {
  'isSynced',
  'farmerId',
  'memberId',
  'updatedAt',
  'isConfirmed',
  'voidedAt',
};

/// The part of a queued payload that goes inside the command.
Map<String, dynamic> commandPayload(Map<String, dynamic> payload) => {
  for (final e in payload.entries)
    if (!serverOwnedFields.contains(e.key)) e.key: e.value,
};
