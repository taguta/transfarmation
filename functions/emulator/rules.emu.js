// Security rules, run against the Firestore emulator.
//   cd functions && npm run test:emulator
const { describe, it, before, after, beforeEach } = require('node:test');
const fs = require('node:fs');
const path = require('node:path');
const {
  initializeTestEnvironment, assertSucceeds, assertFails,
} = require('@firebase/rules-unit-testing');
const {
  doc, getDoc, getDocs, setDoc, updateDoc, deleteDoc, collection, query, where, serverTimestamp,
} = require('firebase/firestore');

let env;
const as = (uid) => env.authenticatedContext(uid).firestore();
const anonymous = () => env.unauthenticatedContext().firestore();
const seed = (fn) => env.withSecurityRulesDisabled((ctx) => fn(ctx.firestore()));

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-transfarmation',
    firestore: { rules: fs.readFileSync(path.join(__dirname, '..', '..', 'firestore.rules'), 'utf8') },
  });
});
after(async () => { await env.cleanup(); });
beforeEach(async () => { await env.clearFirestore(); });

const command = (over = {}) => ({
  type: 'ledger.add', payload: { id: 'e1' }, schemaVersion: 1,
  status: 'pending', createdAt: serverTimestamp(), ...over,
});

describe('commands', () => {
  it('the owner can create a pending command of each allowed type', async () => {
    const db = as('alice');
    for (const type of ['ledger.add', 'ledger.void', 'loan.payment', 'savings.contribution', 'home.rebuild']) {
      await assertSucceeds(setDoc(doc(db, `users/alice/commands/${type}`), command({ type })));
    }
  });

  it('an empty payload is allowed (home.rebuild sends one)', async () => {
    await assertSucceeds(setDoc(doc(as('alice'), 'users/alice/commands/r1'),
      command({ type: 'home.rebuild', payload: {} })));
  });

  it('nobody can create a command in someone else\'s name, or when signed out', async () => {
    await assertFails(setDoc(doc(as('alice'), 'users/bob/commands/c1'), command()));
    await assertFails(setDoc(doc(anonymous(), 'users/alice/commands/c1'), command()));
  });

  it('refuses a command that is not pending, has an unknown type, or carries extra fields', async () => {
    const db = as('alice');
    await assertFails(setDoc(doc(db, 'users/alice/commands/c1'), command({ status: 'applied' })));
    await assertFails(setDoc(doc(db, 'users/alice/commands/c2'), command({ type: 'ledger.delete' })));
    await assertFails(setDoc(doc(db, 'users/alice/commands/c3'), command({ result: 'ok' })));
    await assertFails(setDoc(doc(db, 'users/alice/commands/c4'), command({ schemaVersion: 2 })));
  });

  it('refuses a payload that is not a map, and a createdAt that is not the server time', async () => {
    const db = as('alice');
    await assertFails(setDoc(doc(db, 'users/alice/commands/c1'), command({ payload: 'x' })));
    await assertFails(setDoc(doc(db, 'users/alice/commands/c2'), command({ payload: [1, 2] })));
    await assertFails(setDoc(doc(db, 'users/alice/commands/c3'), command({ createdAt: new Date('2020-01-01') })));
  });

  it('a command can never be edited, deleted or re-sent, so a replay is refused', async () => {
    await seed((db) => setDoc(doc(db, 'users/alice/commands/c1'), { type: 'ledger.add', status: 'applied', payload: {} }));
    const db = as('alice');
    await assertFails(updateDoc(doc(db, 'users/alice/commands/c1'), { status: 'pending' }));
    await assertFails(deleteDoc(doc(db, 'users/alice/commands/c1')));
    await assertFails(setDoc(doc(db, 'users/alice/commands/c1'), command()));
  });

  it('only the owner can read their commands and the server\'s verdict', async () => {
    await seed((db) => setDoc(doc(db, 'users/alice/commands/c1'), { status: 'rejected', reason: 'X' }));
    await assertSucceeds(getDoc(doc(as('alice'), 'users/alice/commands/c1')));
    await assertFails(getDoc(doc(as('bob'), 'users/alice/commands/c1')));
  });
});

describe('money records the farmer writes directly', () => {
  const entry = (over = {}) => ({
    id: 'e1', farmerId: 'alice', type: 'income', category: 'Crop sales', amount: 25, voidedAt: null, ...over,
  });

  it('ledger: add under your own id, with a real amount, and read it back', async () => {
    const db = as('alice');
    await assertSucceeds(setDoc(doc(db, 'ledger_entries/e1'), entry()));
    await assertSucceeds(getDoc(doc(db, 'ledger_entries/e1')));
    await assertFails(setDoc(doc(db, 'ledger_entries/e2'), entry({ farmerId: 'bob' })));
    await assertFails(setDoc(doc(db, 'ledger_entries/e3'), entry({ amount: 0 })));
    await assertFails(setDoc(doc(db, 'ledger_entries/e4'), entry({ amount: -5 })));
    await assertFails(setDoc(doc(db, 'ledger_entries/e5'), entry({ amount: '5' })));
    await assertFails(setDoc(doc(db, 'ledger_entries/e6'), entry({ type: 'gift' })));
    await assertFails(setDoc(doc(db, 'ledger_entries/e7'), entry({ voidedAt: 'x' })));
    await assertFails(getDoc(doc(as('bob'), 'ledger_entries/e1')));
  });

  it('ledger: a line can be voided once, and nothing else about it can change', async () => {
    await seed((db) => setDoc(doc(db, 'ledger_entries/e1'), entry()));
    const db = as('alice');
    await assertFails(updateDoc(doc(db, 'ledger_entries/e1'), { amount: 1 }));
    await assertFails(updateDoc(doc(db, 'ledger_entries/e1'), { voidedAt: null }));
    await assertFails(updateDoc(doc(as('bob'), 'ledger_entries/e1'), { voidedAt: 'now' }));
    await assertSucceeds(updateDoc(doc(db, 'ledger_entries/e1'), { voidedAt: 'now', updatedAt: 'now' }));
    await assertFails(updateDoc(doc(db, 'ledger_entries/e1'), { voidedAt: 'later' }));
    await assertFails(deleteDoc(doc(db, 'ledger_entries/e1')));
  });

  it('loan payment: only on your own approved or disbursed loan, and never edited', async () => {
    await seed(async (db) => {
      await setDoc(doc(db, 'loans/ok'), { farmerId: 'alice', status: 'approved', amount: 1000 });
      await setDoc(doc(db, 'loans/wait'), { farmerId: 'alice', status: 'pending', amount: 1000 });
      await setDoc(doc(db, 'loans/theirs'), { farmerId: 'bob', status: 'approved', amount: 1000 });
    });
    const db = as('alice');
    const pay = (loanId, over = {}) => ({ farmerId: 'alice', loanId, amount: 50, ...over });
    await assertSucceeds(setDoc(doc(db, 'loan_payments/p1'), pay('ok')));
    await assertFails(setDoc(doc(db, 'loan_payments/p2'), pay('wait')));
    await assertFails(setDoc(doc(db, 'loan_payments/p3'), pay('theirs')));
    await assertFails(setDoc(doc(db, 'loan_payments/p4'), pay('ok', { amount: -1 })));
    await assertFails(setDoc(doc(db, 'loan_payments/p5'), pay('ok', { farmerId: 'bob' })));
    await assertFails(updateDoc(doc(db, 'loan_payments/p1'), { amount: 1 }));
    await assertFails(deleteDoc(doc(db, 'loan_payments/p1')));
    await assertFails(getDoc(doc(as('bob'), 'loan_payments/p1')));
  });

  it('savings: you can join an existing group only as yourself, under the expected id', async () => {
    await seed((db) => setDoc(doc(db, 'savings_groups/g1'), { name: 'Mukando' }));
    const db = as('alice');
    const member = (over = {}) => ({ groupId: 'g1', farmerId: 'alice', status: 'active', ...over });
    await assertSucceeds(setDoc(doc(db, 'savings_group_members/g1_alice'), member()));
    await assertFails(setDoc(doc(db, 'savings_group_members/g1_bob'), member({ farmerId: 'bob' })));
    await assertFails(setDoc(doc(db, 'savings_group_members/g1_bob'), member()));
    await assertFails(setDoc(doc(db, 'savings_group_members/oops'), member()));
    await assertFails(setDoc(doc(db, 'savings_group_members/nope_alice'), member({ groupId: 'nope' })));
    await assertFails(deleteDoc(doc(db, 'savings_group_members/g1_alice')));
  });

  it('savings: only a member can record a contribution, and never one already confirmed', async () => {
    await seed(async (db) => {
      await setDoc(doc(db, 'savings_groups/g1'), { name: 'Mukando' });
      await setDoc(doc(db, 'savings_group_members/g1_alice'), { groupId: 'g1', farmerId: 'alice' });
    });
    const tx = (over = {}) => ({
      groupId: 'g1', memberId: 'alice', type: 'contribution', amount: 10, isConfirmed: false, ...over,
    });
    await assertSucceeds(setDoc(doc(as('alice'), 'savings_transactions/t1'), tx()));
    await assertFails(setDoc(doc(as('alice'), 'savings_transactions/t2'), tx({ isConfirmed: true })));
    await assertFails(setDoc(doc(as('alice'), 'savings_transactions/t3'), tx({ type: 'payout' })));
    await assertFails(setDoc(doc(as('alice'), 'savings_transactions/t4'), tx({ amount: 100001 })));
    await assertFails(setDoc(doc(as('alice'), 'savings_transactions/t5'), tx({ memberId: 'bob' })));
    await assertFails(setDoc(doc(as('bob'), 'savings_transactions/t6'), tx({ memberId: 'bob' })));
    await assertFails(updateDoc(doc(as('alice'), 'savings_transactions/t1'), { isConfirmed: true }));
    await assertFails(getDoc(doc(as('bob'), 'savings_transactions/t1')));
  });

  it('a query filtered to the owner works; an unfiltered one does not', async () => {
    const db = as('alice');
    await assertSucceeds(getDocs(query(collection(db, 'ledger_entries'), where('farmerId', '==', 'alice'))));
    await assertFails(getDocs(collection(db, 'ledger_entries')));
  });

  it('the home summary can be read by its owner and never written', async () => {
    await seed((db) => setDoc(doc(db, 'users/alice/home/current'), { tiles: { cashInCents: 1 } }));
    await assertSucceeds(getDoc(doc(as('alice'), 'users/alice/home/current')));
    await assertFails(getDoc(doc(as('bob'), 'users/alice/home/current')));
    await assertFails(setDoc(doc(as('alice'), 'users/alice/home/current'), { tiles: { cashInCents: 999999 } }));
  });
});

describe('loan applications and lenders', () => {
  beforeEach(async () => {
    await seed(async (db) => {
      await setDoc(doc(db, 'verified_experts/lender1'), { profession: 'Lender' });
      await setDoc(doc(db, 'verified_experts/lender2'), { profession: 'Lender' });
      await setDoc(doc(db, 'verified_experts/agro1'), { profession: 'Agronomist' });
      await setDoc(doc(db, 'loans/shared'), { farmerId: 'alice', status: 'pending', amount: 500, shareWithLenders: true });
      await setDoc(doc(db, 'loans/noflag'), { farmerId: 'alice', status: 'pending', amount: 500 });
      await setDoc(doc(db, 'loans/private'), { farmerId: 'alice', status: 'pending', amount: 500, shareWithLenders: false });
    });
  });

  it('a verified lender sees only applications the farmer chose to show lenders', async () => {
    const db = as('lender1');
    await assertSucceeds(getDoc(doc(db, 'loans/shared')));
    await assertFails(getDoc(doc(db, 'loans/noflag')));
    await assertFails(getDoc(doc(db, 'loans/private')));
  });

  it('the Credit Desk query works only when it filters to shared applications', async () => {
    const db = as('lender1');
    await assertSucceeds(getDocs(query(collection(db, 'loans'),
      where('status', '==', 'pending'), where('shareWithLenders', '==', true))));
    await assertFails(getDocs(query(collection(db, 'loans'), where('status', '==', 'pending'))));
  });

  it('other signed-in users, including agronomists, cannot read someone\'s application', async () => {
    await assertFails(getDoc(doc(as('bob'), 'loans/shared')));
    await assertFails(getDoc(doc(as('agro1'), 'loans/shared')));
    await assertFails(getDoc(doc(anonymous(), 'loans/shared')));
  });

  it('the farmer reads their own, shared or not', async () => {
    await assertSucceeds(getDoc(doc(as('alice'), 'loans/noflag')));
  });

  it('a lender can record a decision only on a shared pending application, and only those fields', async () => {
    const decision = { status: 'approved', lenderId: 'lender1', lenderName: 'Bank', decisionNote: 'ok' };
    await assertSucceeds(updateDoc(doc(as('lender1'), 'loans/shared'), decision));
    await assertFails(updateDoc(doc(as('lender1'), 'loans/noflag'), decision));
    await assertFails(updateDoc(doc(as('lender1'), 'loans/shared'), { amount: 1 }));
    await assertFails(updateDoc(doc(as('bob'), 'loans/shared'), decision));
  });

  it('a farmer can apply only as themselves and only as pending', async () => {
    const db = as('carol');
    await assertSucceeds(setDoc(doc(db, 'loans/c1'), { farmerId: 'carol', status: 'pending', amount: 100 }));
    await assertFails(setDoc(doc(db, 'loans/c2'), { farmerId: 'carol', status: 'approved', amount: 100 }));
    await assertFails(setDoc(doc(db, 'loans/c3'), { farmerId: 'alice', status: 'pending', amount: 100 }));
  });

  it('a lender reads payments only on loans that lender decided', async () => {
    await seed(async (db) => {
      await setDoc(doc(db, 'loans/decided'), { farmerId: 'alice', status: 'approved', lenderId: 'lender1' });
      await setDoc(doc(db, 'loan_payments/p1'), { farmerId: 'alice', loanId: 'decided', amount: 50 });
    });
    await assertSucceeds(getDoc(doc(as('lender1'), 'loan_payments/p1')));
    await assertFails(getDoc(doc(as('lender2'), 'loan_payments/p1')));
    await assertFails(getDoc(doc(as('bob'), 'loan_payments/p1')));
    await assertSucceeds(getDoc(doc(as('alice'), 'loan_payments/p1')));
  });
});

describe('savings groups and group orders', () => {
  it('only an admin can create a savings group; nobody can edit or delete one', async () => {
    await seed((db) => setDoc(doc(db, 'admins/boss'), { at: 1 }));
    await assertSucceeds(setDoc(doc(as('boss'), 'savings_groups/g1'), { name: 'Mukando', totalSaved: 0 }));
    await assertFails(setDoc(doc(as('alice'), 'savings_groups/g2'), { name: 'Fake', totalSaved: 1e9 }));
    await assertFails(updateDoc(doc(as('boss'), 'savings_groups/g1'), { totalSaved: 1e9 }));
    await assertFails(deleteDoc(doc(as('boss'), 'savings_groups/g1')));
  });

  it('a participant\'s quantity must be a whole number from 1 to 1000, on their own record', async () => {
    const db = as('alice');
    const part = (uid) => doc(db, `group_orders/o1/participants/${uid}`);
    await assertSucceeds(setDoc(part('alice'), { quantity: 5 }));
    await assertFails(setDoc(part('alice'), { quantity: 0 }));
    await assertFails(setDoc(part('alice'), { quantity: -3 }));
    await assertFails(setDoc(part('alice'), { quantity: 1001 }));
    await assertFails(setDoc(part('alice'), { quantity: 1.5 }));
    await assertFails(setDoc(part('bob'), { quantity: 5 }));
  });

  it('group order totals cannot be set by a client', async () => {
    await assertFails(setDoc(doc(as('alice'), 'group_orders/o1'), { currentQuantity: 99999 }));
  });
});

describe('community posts and marketplace', () => {
  const post = (over = {}) => ({ authorId: 'alice', title: 'Armyworm in Mutoko', content: 'Seen today', ...over });

  it('a post must be under the author\'s own id, with a title and bounded content', async () => {
    const db = as('alice');
    await assertSucceeds(setDoc(doc(db, 'forum_posts/p1'), post()));
    await assertFails(setDoc(doc(db, 'forum_posts/p2'), post({ authorId: 'bob' })));
    await assertFails(setDoc(doc(db, 'forum_posts/p3'), post({ title: '' })));
    await assertFails(setDoc(doc(db, 'forum_posts/p4'), post({ title: 'x'.repeat(201) })));
    await assertFails(setDoc(doc(db, 'forum_posts/p5'), post({ content: 'x'.repeat(5001) })));
    await assertFails(setDoc(doc(anonymous(), 'forum_posts/p6'), post()));
  });

  it('posts are readable by anyone but can never be edited or removed', async () => {
    await seed((db) => setDoc(doc(db, 'forum_posts/p1'), post()));
    await assertSucceeds(getDoc(doc(anonymous(), 'forum_posts/p1')));
    await assertFails(updateDoc(doc(as('alice'), 'forum_posts/p1'), { title: 'changed' }));
    await assertFails(deleteDoc(doc(as('alice'), 'forum_posts/p1')));
  });

  it('a product must be listed by its seller, with a sensible title and price', async () => {
    const db = as('alice');
    const product = (over = {}) => ({ sellerId: 'alice', title: 'Maize', price: 12.5, ...over });
    await assertSucceeds(setDoc(doc(db, 'marketplace_products/m1'), product()));
    await assertFails(setDoc(doc(db, 'marketplace_products/m2'), product({ sellerId: 'bob' })));
    await assertFails(setDoc(doc(db, 'marketplace_products/m3'), product({ price: -1 })));
    await assertFails(setDoc(doc(db, 'marketplace_products/m4'), product({ price: '12' })));
    await assertFails(setDoc(doc(db, 'marketplace_products/m5'), product({ title: 'x'.repeat(201) })));
  });

  it('only the seller can remove their product', async () => {
    await seed((db) => setDoc(doc(db, 'marketplace_products/m1'), { sellerId: 'alice', title: 'Maize', price: 1 }));
    await assertFails(deleteDoc(doc(as('bob'), 'marketplace_products/m1')));
    await assertSucceeds(deleteDoc(doc(as('alice'), 'marketplace_products/m1')));
  });
});

describe('everything else', () => {
  it('a collection with no rule is closed', async () => {
    await seed((db) => setDoc(doc(db, 'secrets/s1'), { v: 1 }));
    await assertFails(getDoc(doc(as('alice'), 'secrets/s1')));
    await assertFails(setDoc(doc(as('alice'), 'secrets/s2'), { v: 1 }));
  });

  it('processed markers and idempotency records are server-only', async () => {
    await seed((db) => setDoc(doc(db, 'processed/alice_c1'), { at: 1 }));
    await assertFails(getDoc(doc(as('alice'), 'processed/alice_c1')));
    await assertFails(setDoc(doc(as('alice'), 'processed_events/e1'), { at: 1 }));
  });

  it('nobody can make themselves an admin or a verified lender', async () => {
    await assertFails(setDoc(doc(as('mallory'), 'admins/mallory'), { at: 1 }));
    await assertFails(setDoc(doc(as('mallory'), 'verified_experts/mallory'), { profession: 'Lender' }));
  });
});

describe('marketplace offers', () => {
  const listing = () => seed((db) => setDoc(doc(db, 'marketplace_products/p1'), { sellerId: 'sally', title: 'Tomatoes', price: 6 }));
  const offer = (over = {}) => ({
    productId: 'p1', productTitle: 'Tomatoes', sellerId: 'sally', buyerId: 'bob', buyerName: 'Bob',
    listedPrice: 6, offeredPrice: 5, message: 'Friday?', status: 'pending',
    createdAt: '2026-11-04T08:00:00Z', respondedAt: null, ...over,
  });
  const existing = (over = {}) => seed((db) => setDoc(doc(db, 'marketplace_offers/o1'), offer(over)));

  it('a buyer can make a pending offer on a real listing', async () => {
    await listing();
    await assertSucceeds(setDoc(doc(as('bob'), 'marketplace_offers/o1'), offer()));
  });

  it('an offer must be made as yourself', async () => {
    await listing();
    await assertFails(setDoc(doc(as('mallory'), 'marketplace_offers/o1'), offer({ buyerId: 'bob' })));
  });

  it('a seller cannot make an offer on their own listing', async () => {
    await listing();
    await assertFails(setDoc(doc(as('sally'), 'marketplace_offers/o1'), offer({ buyerId: 'sally' })));
  });

  it('the offer must name the real seller of a real listing', async () => {
    await listing();
    await assertFails(setDoc(doc(as('bob'), 'marketplace_offers/o1'), offer({ sellerId: 'mallory' })));
    await assertFails(setDoc(doc(as('bob'), 'marketplace_offers/o1'), offer({ productId: 'nope' })));
  });

  it('an offer cannot start as accepted, or with a bad price or message', async () => {
    await listing();
    await assertFails(setDoc(doc(as('bob'), 'marketplace_offers/o1'), offer({ status: 'accepted' })));
    for (const offeredPrice of [0, -1, 2000000, 'five']) {
      await assertFails(setDoc(doc(as('bob'), 'marketplace_offers/o1'), offer({ offeredPrice })));
    }
    await assertFails(setDoc(doc(as('bob'), 'marketplace_offers/o1'), offer({ message: 'x'.repeat(301) })));
  });

  it('only the buyer and the seller can read an offer', async () => {
    await existing();
    await assertSucceeds(getDoc(doc(as('bob'), 'marketplace_offers/o1')));
    await assertSucceeds(getDoc(doc(as('sally'), 'marketplace_offers/o1')));
    await assertFails(getDoc(doc(as('mallory'), 'marketplace_offers/o1')));
    await assertFails(getDoc(doc(anonymous(), 'marketplace_offers/o1')));
  });

  it('a seller can read their offers by query, and a stranger cannot list them', async () => {
    await existing();
    await assertSucceeds(getDocs(query(collection(as('sally'), 'marketplace_offers'), where('sellerId', '==', 'sally'))));
    await assertFails(getDocs(query(collection(as('mallory'), 'marketplace_offers'), where('sellerId', '==', 'sally'))));
  });

  it('the seller can accept or decline a pending offer', async () => {
    await existing();
    await assertSucceeds(updateDoc(doc(as('sally'), 'marketplace_offers/o1'), { status: 'accepted', respondedAt: '2026-11-05T08:00:00Z', updatedAt: 'x' }));
    await existing({ status: 'pending' });
    await assertSucceeds(updateDoc(doc(as('sally'), 'marketplace_offers/o1'), { status: 'declined', respondedAt: '2026-11-05T08:00:00Z' }));
  });

  it('the seller cannot change the price, the people, or withdraw it', async () => {
    await existing();
    await assertFails(updateDoc(doc(as('sally'), 'marketplace_offers/o1'), { status: 'accepted', offeredPrice: 99 }));
    await assertFails(updateDoc(doc(as('sally'), 'marketplace_offers/o1'), { status: 'accepted', buyerId: 'sally' }));
    await assertFails(updateDoc(doc(as('sally'), 'marketplace_offers/o1'), { status: 'withdrawn' }));
  });

  it('the buyer can withdraw but cannot accept their own offer', async () => {
    await existing();
    await assertFails(updateDoc(doc(as('bob'), 'marketplace_offers/o1'), { status: 'accepted' }));
    await assertSucceeds(updateDoc(doc(as('bob'), 'marketplace_offers/o1'), { status: 'withdrawn', respondedAt: '2026-11-05T08:00:00Z' }));
  });

  it('an answered offer cannot be changed again', async () => {
    await existing({ status: 'accepted' });
    await assertFails(updateDoc(doc(as('sally'), 'marketplace_offers/o1'), { status: 'declined' }));
    await assertFails(updateDoc(doc(as('bob'), 'marketplace_offers/o1'), { status: 'withdrawn' }));
  });

  it('a stranger cannot answer an offer, and nobody can delete one', async () => {
    await existing();
    await assertFails(updateDoc(doc(as('mallory'), 'marketplace_offers/o1'), { status: 'accepted' }));
    await assertFails(deleteDoc(doc(as('sally'), 'marketplace_offers/o1')));
    await assertFails(deleteDoc(doc(as('bob'), 'marketplace_offers/o1')));
  });
});

describe('transport load board', () => {
  const job = (over = {}) => ({
    requesterId: 'farai', requesterName: 'Farai', cargo: 'Maize', quantity: '40 bags',
    origin: 'Mutoko', destination: 'Harare', pickupDate: '2026-12-10T00:00:00.000', status: 'open',
    createdAt: '2026-12-03T08:00:00.000', ...over,
  });
  const ref = (uid) => doc(as(uid), 'transport_jobs/j1');
  const existing = (over = {}) => seed((db) => setDoc(doc(db, 'transport_jobs/j1'), job(over)));
  const taken = { status: 'accepted', transporterId: 'tino', transporterName: 'Tino', acceptedAt: 'x' };

  it('a person posts an open load as themselves', async () => {
    await assertSucceeds(setDoc(ref('farai'), job()));
  });

  it('refuses a load in another name, signed out, already taken, or with extra fields', async () => {
    await assertFails(setDoc(ref('mallory'), job()));
    await assertFails(setDoc(doc(anonymous(), 'transport_jobs/j1'), job()));
    await assertFails(setDoc(ref('farai'), job({ status: 'accepted' })));
    await assertFails(setDoc(ref('farai'), job({ transporterId: 'tino' })));
  });

  it('refuses empty, oversized or non-text details', async () => {
    for (const bad of [{ cargo: '' }, { origin: 'x'.repeat(201) }, { quantity: 40 }]) {
      await assertFails(setDoc(ref('farai'), job(bad)));
    }
  });

  it('signed-in people can read the board; the public cannot', async () => {
    await existing();
    await assertSucceeds(getDocs(query(collection(as('tino'), 'transport_jobs'), where('status', '==', 'open'))));
    await assertFails(getDoc(doc(anonymous(), 'transport_jobs/j1')));
  });

  it('another person can take an open load, naming only themselves', async () => {
    await existing();
    await assertFails(updateDoc(ref('tino'), { ...taken, transporterId: 'mallory' }));
    await assertFails(updateDoc(ref('tino'), { ...taken, destination: 'Elsewhere' }));
    await assertSucceeds(updateDoc(ref('tino'), taken));
  });

  it('nobody can take their own load, or one already taken', async () => {
    await existing();
    await assertFails(updateDoc(ref('farai'), { ...taken, transporterId: 'farai' }));
    await existing(taken);
    await assertFails(updateDoc(ref('mallory'), { ...taken, transporterId: 'mallory' }));
  });

  it('the requester cancels an open load and completes a taken one', async () => {
    await existing();
    await assertSucceeds(updateDoc(ref('farai'), { status: 'cancelled', updatedAt: 'x' }));
    await existing(taken);
    await assertSucceeds(updateDoc(ref('farai'), { status: 'completed', updatedAt: 'x' }));
  });

  it('refuses completing an untaken load, cancelling a taken one, or reviving a closed one', async () => {
    await existing();
    await assertFails(updateDoc(ref('farai'), { status: 'completed' }));
    await existing(taken);
    await assertFails(updateDoc(ref('farai'), { status: 'cancelled' }));
    await existing({ status: 'cancelled' });
    await assertFails(updateDoc(ref('farai'), { status: 'completed' }));
    await assertFails(updateDoc(ref('farai'), { status: 'open' }));
  });

  it('strangers cannot close a load, and nobody deletes one', async () => {
    await existing();
    await assertFails(updateDoc(ref('mallory'), { status: 'cancelled' }));
    await assertFails(deleteDoc(ref('farai')));
  });
});

describe('government statistics', () => {
  const verified = (uid, profession) => seed((db) => setDoc(doc(db, `verified_experts/${uid}`), { profession }));
  const stats = () => seed((db) => setDoc(doc(db, 'regional_stats/s1'), { title: 'x', value: 1 }));

  it('only verified government staff read regional statistics', async () => {
    await stats();
    await verified('gov', 'Government');
    await verified('agro', 'Agronomist');
    await assertSucceeds(getDoc(doc(as('gov'), 'regional_stats/s1')));
    await assertFails(getDoc(doc(as('agro'), 'regional_stats/s1')));
    await assertFails(getDoc(doc(as('farai'), 'regional_stats/s1')));
    await assertFails(getDoc(doc(anonymous(), 'regional_stats/s1')));
  });

  it('no client can write statistics, not even government staff', async () => {
    await verified('gov', 'Government');
    await assertFails(setDoc(doc(as('gov'), 'regional_stats/s2'), { value: 9 }));
  });

  it('nobody can verify themselves as government', async () => {
    await assertFails(setDoc(doc(as('farai'), 'verified_experts/farai'), { profession: 'Government' }));
  });
});
