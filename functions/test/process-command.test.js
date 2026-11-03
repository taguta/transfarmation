// Runs the real compiled processCommand (lib/index.js) against an in-memory
// fake of Firestore. See test-support/fake-firebase.js for what it models.
const test = require('node:test');
const assert = require('node:assert/strict');
const { install } = require('../test-support/fake-firebase');

const { db } = install();
const fns = require('../lib/index');

const NOW = new Date().toISOString();
let counter = 0;
const newUser = () => `user${++counter}`;

/** Creates a pending command and runs the function on it, like a trigger would. */
async function run(uid, cmdId, type, payload) {
  const path = `users/${uid}/commands/${cmdId}`;
  db.put(path, { type, payload, schemaVersion: 1, status: 'pending', createdAt: { __server: true } });
  await fns.processCommand({ ref: db.doc(path) }, { params: { uid, cmdId } });
  return db.read(path);
}

const entry = (id, over = {}) => ({
  id, type: 'income', category: 'Crop sales', amount: 100, note: '', date: NOW, ...over,
});

test('ledger.add writes the record itself, as the caller, and marks the command applied', async () => {
  const uid = newUser();
  const cmd = await run(uid, 'ledger_e1', 'ledger.add', { ...entry('e1', { amount: 1200.5 }), farmerId: 'someone-else' });

  assert.equal(cmd.status, 'applied');
  const saved = db.read('ledger_entries/e1');
  assert.equal(saved.farmerId, uid, 'the phone cannot choose the owner');
  assert.equal(saved.amount, 1200.5);
  assert.equal(saved.voidedAt, null);
  assert.equal(saved.sourceCommand, 'ledger_e1');
  assert.ok(db.read(`processed/${uid}_ledger_e1`), 'a processed marker is written');
  assert.ok(cmd.expireAt && cmd.processedAt, 'finished commands are stamped for cleanup');
  assert.equal(db.read(`users/${uid}/home/current`), undefined, 'no summary until one is built');
});

test('ledger.add rejects bad input, says why, and writes nothing', async () => {
  const uid = newUser();
  const cmd = await run(uid, 'ledger_bad', 'ledger.add', entry('bad', { amount: -5 }));
  assert.equal(cmd.status, 'rejected');
  assert.equal(cmd.reason, 'INVALID_AMOUNT');
  assert.match(cmd.message, /more than zero/);
  assert.equal(db.read('ledger_entries/bad'), undefined);
});

test('an id that belongs to someone else is refused; the same person sending again is fine', async () => {
  const a = newUser();
  const b = newUser();
  assert.equal((await run(a, 'ledger_x1', 'ledger.add', entry('x'))).status, 'applied');

  const other = await run(b, 'ledger_x2', 'ledger.add', entry('x', { amount: 999 }));
  assert.equal(other.status, 'rejected');
  assert.equal(other.reason, 'ID_TAKEN');
  assert.equal(db.read('ledger_entries/x').farmerId, a);
  assert.equal(db.read('ledger_entries/x').amount, 100);

  assert.equal((await run(a, 'ledger_x3', 'ledger.add', entry('x'))).status, 'applied');
});

test('an unknown command type and a missing payload are rejected', async () => {
  const uid = newUser();
  assert.equal((await run(uid, 'c1', 'ledger.explode', {})).reason, 'UNKNOWN_TYPE');
  assert.equal((await run(uid, 'c2', 'ledger.add', undefined)).reason, 'INVALID_PAYLOAD');
});

test('a command is processed once even if the trigger fires again', async () => {
  const uid = newUser();
  await run(uid, 'home_rebuild_once', 'home.rebuild', {});
  const cmd = await run(uid, 'ledger_dup', 'ledger.add', entry('dup', { amount: 40 }));
  assert.equal(cmd.status, 'applied');
  const home = () => db.read(`users/${uid}/home/current`);
  assert.deepEqual([home().tiles.cashInCents, home().tiles.entries, home().version], [4000, 1, 2]);

  // Put the command back to pending, as a duplicate delivery would find it.
  const path = `users/${uid}/commands/ledger_dup`;
  db.put(path, { ...cmd, status: 'pending' });
  await fns.processCommand({ ref: db.doc(path) }, { params: { uid, cmdId: 'ledger_dup' } });

  assert.equal(db.read(path).status, 'pending', 'the marker stopped a second run');
  assert.deepEqual([home().tiles.cashInCents, home().tiles.entries, home().version], [4000, 1, 2], 'nothing counted twice');
});

test('ledger.void marks the line void; voiding again or an unknown line is handled', async () => {
  const uid = newUser();
  await run(uid, 'ledger_v1', 'ledger.add', entry('v1'));

  assert.equal((await run(uid, 'ledger_void_v1', 'ledger.void', { id: 'v1' })).status, 'applied');
  assert.ok(db.read('ledger_entries/v1').voidedAt, 'voidedAt is set by the server');

  assert.equal((await run(uid, 'ledger_void_v1b', 'ledger.void', { id: 'v1' })).status, 'applied', 'already void is fine');
  assert.equal((await run(uid, 'ledger_void_none', 'ledger.void', { id: 'nope' })).reason, 'NOT_FOUND');

  const other = newUser();
  assert.equal((await run(other, 'ledger_void_theirs', 'ledger.void', { id: 'v1' })).reason, 'NOT_YOURS');
});

test('ledger.void waits (retries later) when the entry\'s own command is still pending', async () => {
  const uid = newUser();
  db.put(`users/${uid}/commands/ledger_w1`, { type: 'ledger.add', status: 'pending', payload: entry('w1') });

  await assert.rejects(
    run(uid, 'ledger_void_w1', 'ledger.void', { id: 'w1' }),
    /not processed yet/,
  );
  assert.equal(db.read(`users/${uid}/commands/ledger_void_w1`).status, 'pending', 'left pending for the retry');
  assert.equal(db.read(`processed/${uid}_ledger_void_w1`), undefined);
});

test('home.rebuild builds the summary from history, ignoring voided and unusable lines', async () => {
  const uid = newUser();
  db.put('ledger_entries/h1', { farmerId: uid, type: 'income', amount: 100 });
  db.put('ledger_entries/h2', { farmerId: uid, type: 'income', amount: 50.5, voidedAt: { toMillis: () => 1 } });
  db.put('ledger_entries/h3', { farmerId: uid, type: 'expense', amount: 30.25 });
  db.put('ledger_entries/h4', { farmerId: 'someone-else', type: 'income', amount: 9999 });
  db.put('loans/lA', { farmerId: uid, amount: 1000, status: 'approved' });
  db.put('loans/lB', { farmerId: uid, amount: 500, status: 'pending' });
  db.put('loan_payments/pA', { farmerId: uid, loanId: 'lA', amount: 250.25 });

  const cmd = await run(uid, 'home_rebuild_1', 'home.rebuild', {});
  assert.equal(cmd.status, 'applied');
  const home = db.read(`users/${uid}/home/current`);
  assert.deepEqual(home.tiles, {
    cashInCents: 10000, cashOutCents: 3025, entries: 2, debtCents: 74975, activeLoans: 1,
  });
  assert.ok(home.rebuiltAt && home.updatedAt);
  assert.equal(home.version, 1);

  const again = await run(uid, 'home_rebuild_2', 'home.rebuild', {});
  assert.equal(again.status, 'rejected');
  assert.equal(again.reason, 'TOO_SOON');
});

test('once a summary exists, ledger commands keep it exact in the same transaction', async () => {
  const uid = newUser();
  await run(uid, 'home_rebuild_a', 'home.rebuild', {});
  const tiles = () => db.read(`users/${uid}/home/current`).tiles;
  assert.deepEqual(tiles(), { cashInCents: 0, cashOutCents: 0, entries: 0, debtCents: 0, activeLoans: 0 });

  await run(uid, 'ledger_i1', 'ledger.add', entry('i1', { amount: 20 }));
  await run(uid, 'ledger_i2', 'ledger.add', entry('i2', { type: 'expense', amount: 7.25 }));
  assert.deepEqual(
    [tiles().cashInCents, tiles().cashOutCents, tiles().entries], [2000, 725, 2],
  );

  await run(uid, 'ledger_void_i1', 'ledger.void', { id: 'i1' });
  assert.deepEqual(
    [tiles().cashInCents, tiles().cashOutCents, tiles().entries], [0, 725, 1],
  );

  // A rejected command and a repeat of an applied one change nothing.
  await run(uid, 'ledger_i3', 'ledger.add', entry('i3', { amount: 0 }));
  await run(uid, 'ledger_i2again', 'ledger.add', entry('i2', { type: 'expense', amount: 7.25 }));
  assert.deepEqual([tiles().cashOutCents, tiles().entries], [725, 1]);
  assert.equal(db.read(`users/${uid}/home/current`).version, 4, 'one version bump per real change');
});

test('loan.payment: only on the farmer\'s own approved or disbursed loan', async () => {
  const uid = newUser();
  db.put('loans/own-approved', { farmerId: uid, amount: 1000, status: 'approved' });
  db.put('loans/own-disbursed', { farmerId: uid, amount: 800, status: 'disbursed' });
  db.put('loans/own-pending', { farmerId: uid, amount: 500, status: 'pending' });
  db.put('loans/not-mine', { farmerId: 'other', amount: 500, status: 'approved' });
  const pay = (id, loanId, amount = 250) => ({ id, loanId, amount, date: NOW, method: 'EcoCash' });

  assert.equal((await run(uid, 'pay1', 'loan.payment', pay('pay1', 'own-pending'))).reason, 'LOAN_NOT_ACTIVE');
  assert.equal((await run(uid, 'pay2', 'loan.payment', pay('pay2', 'not-mine'))).reason, 'LOAN_NOT_FOUND');
  assert.equal((await run(uid, 'pay3', 'loan.payment', pay('pay3', 'missing'))).reason, 'LOAN_NOT_FOUND');
  assert.equal((await run(uid, 'pay4', 'loan.payment', pay('pay4', 'own-approved', 0))).reason, 'INVALID_AMOUNT');
  assert.equal(db.read('loan_payments/pay1'), undefined);

  assert.equal((await run(uid, 'pay5', 'loan.payment', pay('pay5', 'own-approved'))).status, 'applied');
  assert.equal((await run(uid, 'pay6', 'loan.payment', pay('pay6', 'own-disbursed'))).status, 'applied');
  const saved = db.read('loan_payments/pay5');
  assert.deepEqual([saved.farmerId, saved.loanId, saved.amount], [uid, 'own-approved', 250]);
});

test('savings.contribution: the group must exist; it is never confirmed by the phone', async () => {
  const uid = newUser();
  const c = (id, over = {}) => ({ id, groupId: 'g1', memberName: 'Tendai', amount: 20, date: NOW, ...over });

  assert.equal((await run(uid, 's1', 'savings.contribution', c('s1'))).reason, 'GROUP_NOT_FOUND');
  db.put('savings_groups/g1', { name: 'Mukando' });
  db.put(`savings_group_members/g1_${uid}`, { groupId: 'g1', farmerId: uid });

  assert.equal((await run(uid, 's2', 'savings.contribution', c('s2', { isConfirmed: true, memberId: 'other' }))).status, 'applied');
  const saved = db.read('savings_transactions/s2');
  assert.equal(saved.isConfirmed, false);
  assert.equal(saved.memberId, uid);
  assert.equal(saved.type, 'contribution');

  assert.equal((await run(uid, 's3', 'savings.contribution', c('s3', { amount: 100001 }))).reason, 'AMOUNT_TOO_LARGE');
  assert.equal((await run(uid, 's4', 'savings.contribution', c('s4', { type: 'payout' }))).reason, 'INVALID_TYPE');
});

test('debt is recomputed when a loan or payment changes, and ignored before a summary exists', async () => {
  const uid = newUser();
  db.put('loans/d1', { farmerId: uid, amount: 1000, status: 'approved' });
  await fns.refreshDebtOnLoanWrite({
    before: { data: () => undefined },
    after: { data: () => ({ farmerId: uid, amount: 1000, status: 'approved' }) },
  });
  assert.equal(db.read(`users/${uid}/home/current`), undefined, 'no baseline yet, nothing written');

  await run(uid, 'home_rebuild_d', 'home.rebuild', {});
  assert.equal(db.read(`users/${uid}/home/current`).tiles.debtCents, 100000);

  db.put('loan_payments/dp1', { farmerId: uid, loanId: 'd1', amount: 400 });
  await fns.refreshDebtOnPayment({ data: () => ({ farmerId: uid }) });
  const home = db.read(`users/${uid}/home/current`);
  assert.equal(home.tiles.debtCents, 60000);
  assert.equal(home.version, 2);

  // Nothing changed: no needless write.
  await fns.refreshDebtOnPayment({ data: () => ({ farmerId: uid }) });
  assert.equal(db.read(`users/${uid}/home/current`).version, 2);

  // A lender's note on the loan does not change what is owed.
  await fns.refreshDebtOnLoanWrite({
    before: { data: () => ({ farmerId: uid, amount: 1000, status: 'approved' }) },
    after: { data: () => ({ farmerId: uid, amount: 1000, status: 'approved', decisionNote: 'ok' }) },
  });
  assert.equal(db.read(`users/${uid}/home/current`).version, 2);
});

test('savings.join makes the caller a member; a repeat and an unknown group are handled', async () => {
  const uid = newUser();
  db.put('savings_groups/g1', { name: 'Mukando', totalSaved: 0 });

  assert.equal((await run(uid, 'join1', 'savings.join', { groupId: 'g1' })).status, 'applied');
  const member = db.read(`savings_group_members/g1_${uid}`);
  assert.equal(member.farmerId, uid);
  assert.equal(member.status, 'active');

  assert.equal((await run(uid, 'join2', 'savings.join', { groupId: 'g1', farmerId: 'other' })).status, 'applied');
  assert.equal(db.read('savings_group_members/g1_other'), undefined, 'the phone cannot enrol someone else');

  assert.equal((await run(uid, 'join3', 'savings.join', { groupId: 'nope' })).reason, 'GROUP_NOT_FOUND');
  assert.equal((await run(uid, 'join4', 'savings.join', {})).reason, 'INVALID_ID');
});

test('savings.contribution needs membership of that group', async () => {
  const uid = newUser();
  db.put('savings_groups/g2', { name: 'Mukando', totalSaved: 0 });
  const contribution = (id) => ({ id, groupId: 'g2', memberName: 'Me', amount: 5, date: NOW });

  const before = await run(uid, 'sc1', 'savings.contribution', contribution('sc1'));
  assert.equal(before.status, 'rejected');
  assert.equal(before.reason, 'NOT_A_MEMBER');
  assert.equal(db.read('savings_transactions/sc1'), undefined);

  await run(uid, 'join', 'savings.join', { groupId: 'g2' });
  assert.equal((await run(uid, 'sc2', 'savings.contribution', contribution('sc2'))).status, 'applied');
  assert.equal(db.read('savings_transactions/sc2').memberId, uid);
});
