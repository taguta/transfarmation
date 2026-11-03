import * as functions from 'firebase-functions';
import * as admin from 'firebase-admin';

import {
  LedgerLine,
  Tiles,
  computeDebt,
  ledgerDelta,
  rebuildAllowed,
  sumLedger,
} from './home';
import {
  Checked,
  REPAYABLE_LOAN_STATUSES,
  validateLedgerAdd,
  validateLedgerVoid,
  validateLoanPayment,
  validateSavingsContribution,
  validateSavingsJoin,
} from './commands';

admin.initializeApp();
const db = admin.firestore();

/**
 * Runs [apply] at most once per trigger event. Firestore triggers can be
 * delivered more than once, so every function that changes a running total
 * records the event id in `processed_events` inside the same transaction.
 */
async function once(
  eventId: string,
  apply: (tx: admin.firestore.Transaction) => Promise<void>,
): Promise<void> {
  const marker = db.doc(`processed_events/${eventId}`);
  await db.runTransaction(async (tx) => {
    // All reads come before writes in a transaction.
    const seen = await tx.get(marker);
    if (seen.exists) return;
    await apply(tx);
    tx.set(marker, {
      processedAt: admin.firestore.FieldValue.serverTimestamp(),
      // Lets a TTL policy on `expireAt` clean these up after 30 days.
      expireAt: admin.firestore.Timestamp.fromMillis(Date.now() + 30 * 24 * 3600 * 1000),
    });
  });
}

function isConfirmed(data: admin.firestore.DocumentData | undefined): boolean {
  return data?.isConfirmed === true || data?.isConfirmed === 1;
}

// 1. Maintain `totalSaved` for savings groups.
// Only confirmed contributions count. Members cannot confirm their own (see
// firestore.rules); a treasurer or admin confirms them with the Admin SDK.
export const rollupSavingsTransactions = functions.firestore
  .document('savings_transactions/{txId}')
  .onWrite(async (change, context) => {
    const beforeData = change.before.data();
    const afterData = change.after.data();

    const groupId = afterData?.groupId || beforeData?.groupId;
    if (!groupId) return null;

    const amountOf = (d: admin.firestore.DocumentData | undefined) =>
      isConfirmed(d) && typeof d?.amount === 'number' && d.amount > 0 ? d.amount : 0;
    const difference = amountOf(afterData) - amountOf(beforeData);
    if (difference === 0) return null;

    await once(context.eventId, async (tx) => {
      tx.update(db.doc(`savings_groups/${groupId}`), {
        totalSaved: admin.firestore.FieldValue.increment(difference),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    });
    return null;
  });

// 2. Maintain `currentQuantity` for group orders.
// The rules limit each participant to a whole quantity from 1 to 1000.
export const rollupGroupOrderQuantities = functions.firestore
  .document('group_orders/{orderId}/participants/{participantId}')
  .onWrite(async (change, context) => {
    const orderId = context.params.orderId;

    const quantityOf = (d: admin.firestore.DocumentData | undefined) => {
      const q = d?.quantity;
      return typeof q === 'number' && Number.isInteger(q) && q > 0 && q <= 1000 ? q : 0;
    };
    const difference = quantityOf(change.after.data()) - quantityOf(change.before.data());
    if (difference === 0) return null;

    await once(context.eventId, async (tx) => {
      tx.update(db.doc(`group_orders/${orderId}`), {
        currentQuantity: admin.firestore.FieldValue.increment(difference),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    });
    return null;
  });

// 3. Push a community alert to everyone following the region.
// The app writes posts to `forum_posts`. Anyone may tick "alert", but only a
// post by a verified agronomist or veterinarian is pushed, so the feature
// cannot be used to spam a whole region.
export const notifyOnCommunityAlert = functions.firestore
  .document('forum_posts/{postId}')
  .onCreate(async (snapshot) => {
    const data = snapshot.data();
    if (data.isAlert !== true && data.isAlert !== 1) return null;

    const region = typeof data.region === 'string' ? data.region.trim() : '';
    const authorId = typeof data.authorId === 'string' ? data.authorId : '';
    if (!region || !authorId) return null;

    const expert = await db.doc(`verified_experts/${authorId}`).get();
    if (!expert.exists) {
      console.log(`Alert ${snapshot.id} not pushed: author is not a verified expert`);
      return null;
    }

    const topic = `region_${region.replace(/[^A-Za-z0-9]+/g, '_').toLowerCase()}`;
    try {
      await admin.messaging().send({
        notification: {
          title: `Farmer alert: ${region}`,
          body: typeof data.title === 'string' && data.title
            ? data.title.slice(0, 200)
            : 'A new urgent agricultural alert was posted in your region.',
        },
        topic,
      });
      console.log(`Alert ${snapshot.id} sent to topic ${topic}`);
    } catch (error) {
      console.error('Error sending alert notification:', error);
    }
    return null;
  });

// ── Commands ──────────────────────────────────────────────────────────
//
// A phone never writes money records itself. It creates a command document at
// `users/{uid}/commands/{cmdId}`; this function validates it and is the only
// writer of the ledger, loan payments and savings transactions. The result
// (`applied` or `rejected`, with a reason) is written back to the command, and
// the phone updates its own copy when it sees it.
//
// Each command is processed exactly once: the transaction checks and writes a
// marker at `processed/{uid}_{cmdId}`, so a duplicate trigger does nothing.

type Outcome =
  | { status: 'applied' }
  | { status: 'rejected'; reason: string; message: string };

const applied = (): Outcome => ({ status: 'applied' });
const rejected = (reason: string, message: string): Outcome => ({ status: 'rejected', reason, message });
const fromInvalid = (c: Extract<Checked<unknown>, { ok: false }>): Outcome =>
  rejected(c.code, c.message);

/** Thrown to make Cloud Functions try again later (an infrastructure-style failure). */
class RetryLater extends Error {}

type Handler = (
  tx: admin.firestore.Transaction,
  uid: string,
  cmdId: string,
  payload: unknown,
) => Promise<Outcome>;

const now = () => admin.firestore.FieldValue.serverTimestamp();

// ── Home summary: users/{uid}/home/current ────────────────────────────
// Whole cents, kept exact by updating it inside the same transaction that
// applies each ledger command. It only exists once a `home.rebuild` has built
// a baseline from the farmer's history; until then incrementing would show
// only the new entries.

const homeRef = (uid: string) => db.doc(`users/${uid}/home/current`);

const hasBaseline = (home: admin.firestore.DocumentSnapshot): boolean =>
  home.exists && !!home.data()?.rebuiltAt;

function bumpHome(
  tx: admin.firestore.Transaction,
  uid: string,
  home: admin.firestore.DocumentSnapshot,
  delta: Pick<Tiles, 'cashInCents' | 'cashOutCents' | 'entries'>,
): void {
  if (!hasBaseline(home)) return;
  const inc = admin.firestore.FieldValue.increment;
  tx.update(homeRef(uid), {
    'tiles.cashInCents': inc(delta.cashInCents),
    'tiles.cashOutCents': inc(delta.cashOutCents),
    'tiles.entries': inc(delta.entries),
    version: inc(1),
    updatedAt: now(),
  });
}

const loanLines = (snap: admin.firestore.QuerySnapshot) =>
  snap.docs.map((d) => ({
    id: d.id,
    amount: d.data().amount as number,
    status: String(d.data().status),
  }));

const paymentLines = (snap: admin.firestore.QuerySnapshot) =>
  snap.docs.map((d) => ({
    loanId: String(d.data().loanId),
    amount: d.data().amount as number,
  }));

const handlers: Record<string, Handler> = {
  'ledger.add': async (tx, uid, cmdId, payload) => {
    const v = validateLedgerAdd(payload);
    if (!v.ok) return fromInvalid(v);
    const ref = db.doc(`ledger_entries/${v.value.id}`);
    const [existing, home] = await Promise.all([tx.get(ref), tx.get(homeRef(uid))]);
    if (existing.exists) {
      // The same phone sending again is fine; someone else's id is not.
      return existing.data()?.farmerId === uid
        ? applied()
        : rejected('ID_TAKEN', 'That ledger entry id is already in use.');
    }
    tx.set(ref, {
      ...v.value,
      farmerId: uid,
      voidedAt: null,
      createdAt: now(),
      sourceCommand: cmdId,
    });
    bumpHome(tx, uid, home, ledgerDelta(v.value.type, v.value.amount, 1));
    return applied();
  },

  'ledger.void': async (tx, uid, _cmdId, payload) => {
    const v = validateLedgerVoid(payload);
    if (!v.ok) return fromInvalid(v);
    const ref = db.doc(`ledger_entries/${v.value.id}`);
    const [entry, home] = await Promise.all([tx.get(ref), tx.get(homeRef(uid))]);
    if (!entry.exists) {
      // The entry may still be waiting for its own command to be processed.
      const addCmd = await tx.get(db.doc(`users/${uid}/commands/ledger_${v.value.id}`));
      if (addCmd.exists && addCmd.data()?.status === 'pending') {
        throw new RetryLater(`ledger.add for ${v.value.id} is not processed yet`);
      }
      return rejected('NOT_FOUND', 'That ledger entry was not found.');
    }
    const data = entry.data()!;
    if (data.farmerId !== uid) return rejected('NOT_YOURS', 'That ledger entry is not yours.');
    if (data.voidedAt) return applied(); // already void
    tx.update(ref, { voidedAt: now() });
    if (data.type === 'income' || data.type === 'expense') {
      bumpHome(tx, uid, home, ledgerDelta(data.type, data.amount as number, -1));
    }
    return applied();
  },

  // Builds (or rebuilds) the home summary from the farmer's whole history.
  // The app asks for it when the summary does not exist yet.
  'home.rebuild': async (tx, uid) => {
    const [home, entries, loans, payments] = await Promise.all([
      tx.get(homeRef(uid)),
      tx.get(db.collection('ledger_entries').where('farmerId', '==', uid)),
      tx.get(db.collection('loans').where('farmerId', '==', uid)),
      tx.get(db.collection('loan_payments').where('farmerId', '==', uid)),
    ]);
    const last = home.data()?.rebuiltAt as admin.firestore.Timestamp | undefined;
    if (!rebuildAllowed(last ? last.toMillis() : null, Date.now())) {
      return rejected('TOO_SOON', 'Your summary was rebuilt a moment ago.');
    }
    const cash = sumLedger(entries.docs.map((d) => d.data() as LedgerLine));
    const debt = computeDebt(loanLines(loans), paymentLines(payments));
    tx.set(
      homeRef(uid),
      {
        tiles: { ...cash, ...debt },
        version: admin.firestore.FieldValue.increment(1),
        rebuiltAt: now(),
        updatedAt: now(),
      },
      { merge: true },
    );
    return applied();
  },

  'loan.payment': async (tx, uid, cmdId, payload) => {
    const v = validateLoanPayment(payload);
    if (!v.ok) return fromInvalid(v);
    const loanRef = db.doc(`loans/${v.value.loanId}`);
    const payRef = db.doc(`loan_payments/${v.value.id}`);
    const [loan, existing] = await Promise.all([tx.get(loanRef), tx.get(payRef)]);

    if (existing.exists) {
      return existing.data()?.farmerId === uid
        ? applied()
        : rejected('ID_TAKEN', 'That payment id is already in use.');
    }
    if (!loan.exists || loan.data()?.farmerId !== uid) {
      return rejected('LOAN_NOT_FOUND', 'That loan was not found on your account.');
    }
    if (!REPAYABLE_LOAN_STATUSES.includes(String(loan.data()?.status))) {
      return rejected('LOAN_NOT_ACTIVE', 'Payments can only be recorded on an approved loan.');
    }
    tx.set(payRef, {
      id: v.value.id,
      loanId: v.value.loanId,
      amount: v.value.amount,
      date: v.value.date,
      method: v.value.method,
      farmerId: uid,
      createdAt: now(),
      sourceCommand: cmdId,
    });
    return applied();
  },

  // Joining is a request the server records. A repeat is harmless.
  'savings.join': async (tx, uid, cmdId, payload) => {
    const v = validateSavingsJoin(payload);
    if (!v.ok) return fromInvalid(v);
    const groupRef = db.doc(`savings_groups/${v.value.groupId}`);
    const memberRef = db.doc(`savings_group_members/${v.value.groupId}_${uid}`);
    const [group, member] = await Promise.all([tx.get(groupRef), tx.get(memberRef)]);
    if (member.exists) return applied();
    if (!group.exists) return rejected('GROUP_NOT_FOUND', 'That savings group was not found.');
    tx.set(memberRef, {
      groupId: v.value.groupId,
      farmerId: uid,
      status: 'active',
      joinedAt: now(),
      sourceCommand: cmdId,
    });
    return applied();
  },

  'savings.contribution': async (tx, uid, cmdId, payload) => {
    const v = validateSavingsContribution(payload);
    if (!v.ok) return fromInvalid(v);
    const groupRef = db.doc(`savings_groups/${v.value.groupId}`);
    const txRef = db.doc(`savings_transactions/${v.value.id}`);
    const memberRef = db.doc(`savings_group_members/${v.value.groupId}_${uid}`);
    const [group, existing, member] = await Promise.all([
      tx.get(groupRef), tx.get(txRef), tx.get(memberRef),
    ]);

    if (existing.exists) {
      return existing.data()?.memberId === uid
        ? applied()
        : rejected('ID_TAKEN', 'That contribution id is already in use.');
    }
    if (!group.exists) return rejected('GROUP_NOT_FOUND', 'That savings group was not found.');
    if (!member.exists) {
      return rejected('NOT_A_MEMBER', 'Join this savings group before recording a contribution.');
    }
    // A treasurer or admin confirms it later; only then does it count towards
    // the group's total (see rollupSavingsTransactions).
    tx.set(txRef, {
      id: v.value.id,
      groupId: v.value.groupId,
      memberId: uid,
      memberName: v.value.memberName,
      type: 'contribution',
      amount: v.value.amount,
      date: v.value.date,
      isConfirmed: false,
      createdAt: now(),
      sourceCommand: cmdId,
    });
    return applied();
  },
};

export const processCommand = functions
  // Retry on thrown errors (e.g. RetryLater), not on business rejections.
  .runWith({ failurePolicy: true })
  .firestore.document('users/{uid}/commands/{cmdId}')
  .onCreate(async (snap, context) => {
    const { uid, cmdId } = context.params as { uid: string; cmdId: string };

    await db.runTransaction(async (tx) => {
      const marker = db.doc(`processed/${uid}_${cmdId}`);
      const [done, current] = await Promise.all([tx.get(marker), tx.get(snap.ref)]);
      if (done.exists) return;
      const cmd = current.data();
      if (!cmd || cmd.status !== 'pending') return;

      const handler = handlers[String(cmd.type)];
      const outcome: Outcome = handler
        ? await handler(tx, uid, cmdId, cmd.payload)
        : rejected('UNKNOWN_TYPE', `Unknown command type: ${String(cmd.type)}`);

      const expireAt = admin.firestore.Timestamp.fromMillis(Date.now() + 30 * 24 * 3600 * 1000);
      tx.set(marker, { processedAt: now(), expireAt, status: outcome.status });
      tx.update(snap.ref, {
        status: outcome.status,
        ...(outcome.status === 'rejected'
          ? { reason: outcome.reason, message: outcome.message }
          : {}),
        processedAt: now(),
        // A TTL policy on `expireAt` removes finished commands after 30 days.
        expireAt,
      });
    });
  });

/**
 * What a farmer owes depends on loans and payments, which change in more ways
 * than one command, so it is recomputed from scratch (and is therefore safe
 * to run twice). Does nothing until the summary has a baseline.
 */
async function refreshDebt(uid: string): Promise<void> {
  await db.runTransaction(async (tx) => {
    const [home, loans, payments] = await Promise.all([
      tx.get(homeRef(uid)),
      tx.get(db.collection('loans').where('farmerId', '==', uid)),
      tx.get(db.collection('loan_payments').where('farmerId', '==', uid)),
    ]);
    if (!hasBaseline(home)) return;
    const debt = computeDebt(loanLines(loans), paymentLines(payments));
    const tiles = home.data()?.tiles ?? {};
    if (tiles.debtCents === debt.debtCents && tiles.activeLoans === debt.activeLoans) return;
    tx.update(homeRef(uid), {
      'tiles.debtCents': debt.debtCents,
      'tiles.activeLoans': debt.activeLoans,
      version: admin.firestore.FieldValue.increment(1),
      updatedAt: now(),
    });
  });
}

export const refreshDebtOnLoanWrite = functions.firestore
  .document('loans/{loanId}')
  .onWrite(async (change) => {
    const before = change.before.data();
    const after = change.after.data();
    const uid = after?.farmerId ?? before?.farmerId;
    if (typeof uid !== 'string') return null;
    // Edits that cannot change what is owed (a lender's note) are ignored.
    if (before && after && before.status === after.status && before.amount === after.amount) {
      return null;
    }
    await refreshDebt(uid);
    return null;
  });

export const refreshDebtOnPayment = functions.firestore
  .document('loan_payments/{paymentId}')
  .onCreate(async (snap) => {
    const uid = snap.data().farmerId;
    if (typeof uid === 'string') await refreshDebt(uid);
    return null;
  });

// Removed in this version:
// * onFarmModified: it wrote a server Timestamp into `updatedAt`, which the
//   app stores as a string, so changed farms stopped syncing. The app now
//   stamps `updatedAt` on every farm write itself.
// * monitorIotTelemetry: it read `iot_telemetry` and `iot_devices`, which
//   nothing writes. Rebuild it when a real sensor pipeline exists, writing
//   hourly summaries rather than raw readings.
// After deploying, delete the two old functions from the project:
//   firebase functions:delete onFarmModified monitorIotTelemetry

// 4. Weather forecasts (Open-Meteo -> weather_forecasts)
export { refreshWeatherForecasts, refreshWeatherNow } from './weather';
