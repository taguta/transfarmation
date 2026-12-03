// The real functions, triggered by real Firestore events in the emulator.
//   cd functions && npm run test:emulator
// A phone creates a command; the function runs by itself; we wait for the verdict.
const { describe, it, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { initializeTestEnvironment } = require('@firebase/rules-unit-testing');
const { doc, getDoc, setDoc, serverTimestamp } = require('firebase/firestore');

let env;
const asUser = (uid) => env.authenticatedContext(uid).firestore();
const admin = async (fn) => {
  let result;
  await env.withSecurityRulesDisabled(async (ctx) => { result = await fn(ctx.firestore()); });
  return result;
};
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let n = 0;
const newUser = () => `emu_user_${Date.now()}_${++n}`;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-transfarmation',
    firestore: { rules: fs.readFileSync(path.join(__dirname, '..', '..', 'firestore.rules'), 'utf8') },
  });
  await warmUp();
});
after(async () => { await env.cleanup(); });
beforeEach(async () => { await env.clearFirestore(); });

/** Sends a command the way the app does (through the rules). */
async function send(uid, cmdId, type, payload) {
  await setDoc(doc(asUser(uid), `users/${uid}/commands/${cmdId}`), {
    type, payload, schemaVersion: 1, status: 'pending', createdAt: serverTimestamp(),
  });
}

/** Waits until [check] returns a value, polling; fails with [what] after the timeout. */
async function until(what, check, ms = 20000) {
  const end = Date.now() + ms;
  for (;;) {
    const v = await check();
    if (v) return v;
    if (Date.now() > end) assert.fail(`timed out waiting for ${what}`);
    await sleep(250);
  }
}

const verdict = (uid, cmdId) => until(`command ${cmdId} to finish`, async () => {
  const snap = await admin((db) => getDoc(doc(db, `users/${uid}/commands/${cmdId}`)));
  const d = snap.data();
  return d && d.status !== 'pending' ? d : null;
});
const read = async (p) => (await admin((db) => getDoc(doc(db, p)))).data();
const entry = (id, over = {}) => ({
  id, type: 'income', category: 'Crop sales', amount: 100, note: '', date: new Date().toISOString(), ...over,
});

// The emulator can drop events written before its triggers are listening, so
// send throwaway commands until one comes back before testing anything.
async function warmUp() {
  for (let attempt = 1; attempt <= 12; attempt++) {
    const uid = newUser();
    await send(uid, 'warmup', 'home.rebuild', {});
    try {
      await until('warm-up', async () => {
        const d = await read(`users/${uid}/commands/warmup`);
        return d && d.status !== 'pending';
      }, 5000);
      if (attempt > 1) console.log(`functions emulator answered on attempt ${attempt}`);
      return;
    } catch (_) { /* try again */ }
  }
  assert.fail('the functions emulator never answered');
}

describe('commands through the deployed trigger', () => {
  it('ledger.add is applied, written under the caller, and the command says so', async () => {
    const uid = newUser();
    await send(uid, 'ledger_e1', 'ledger.add', { ...entry('e1', { amount: 12.5 }), farmerId: 'someone-else' });
    const cmd = await verdict(uid, 'ledger_e1');
    assert.equal(cmd.status, 'applied');
    const saved = await read('ledger_entries/e1');
    assert.equal(saved.farmerId, uid);
    assert.equal(saved.amount, 12.5);
  });

  it('a bad amount is rejected with a reason and nothing is written', async () => {
    const uid = newUser();
    await send(uid, 'ledger_bad', 'ledger.add', entry('bad', { amount: -1 }));
    const cmd = await verdict(uid, 'ledger_bad');
    assert.equal(cmd.status, 'rejected');
    assert.equal(cmd.reason, 'INVALID_AMOUNT');
    assert.equal(await read('ledger_entries/bad'), undefined);
  });

  it('home.rebuild then ledger commands keep the summary exact', async () => {
    const uid = newUser();
    await send(uid, 'home_rebuild_1', 'home.rebuild', {});
    assert.equal((await verdict(uid, 'home_rebuild_1')).status, 'applied');

    await send(uid, 'ledger_a', 'ledger.add', entry('a', { amount: 20 }));
    await send(uid, 'ledger_b', 'ledger.add', entry('b', { type: 'expense', amount: 7.25 }));
    await verdict(uid, 'ledger_a');
    await verdict(uid, 'ledger_b');

    const home = await until('the summary to count both lines', async () => {
      const h = await read(`users/${uid}/home/current`);
      return h && h.tiles.entries === 2 ? h : null;
    });
    assert.equal(home.tiles.cashInCents, 2000);
    assert.equal(home.tiles.cashOutCents, 725);
  });

  it('a void sent straight after its add waits for the add, then applies (failurePolicy retry)', async () => {
    const uid = newUser();
    await send(uid, 'ledger_w', 'ledger.add', entry('w'));
    await send(uid, 'ledger_void_w', 'ledger.void', { id: 'w' });
    assert.equal((await verdict(uid, 'ledger_w')).status, 'applied');
    assert.equal((await verdict(uid, 'ledger_void_w')).status, 'applied');
    assert.ok((await read('ledger_entries/w')).voidedAt);
  });

  it('the same id from two different people never lets one overwrite the other', async () => {
    const a = newUser();
    const b = newUser();
    await send(a, 'ledger_x1', 'ledger.add', entry('same', { amount: 1 }));
    assert.equal((await verdict(a, 'ledger_x1')).status, 'applied');
    await send(b, 'ledger_x2', 'ledger.add', entry('same', { amount: 999 }));
    assert.equal((await verdict(b, 'ledger_x2')).reason, 'ID_TAKEN');
    assert.equal((await read('ledger_entries/same')).amount, 1);
  });

  it('loan.payment is applied on an approved loan and refused on a pending one', async () => {
    const uid = newUser();
    await admin(async (db) => {
      await setDoc(doc(db, 'loans/ok'), { farmerId: uid, amount: 1000, status: 'approved' });
      await setDoc(doc(db, 'loans/wait'), { farmerId: uid, amount: 500, status: 'pending' });
    });
    const pay = (id, loanId) => ({ id, loanId, amount: 100, date: new Date().toISOString() });
    await send(uid, 'pay1', 'loan.payment', pay('pay1', 'ok'));
    await send(uid, 'pay2', 'loan.payment', pay('pay2', 'wait'));
    assert.equal((await verdict(uid, 'pay1')).status, 'applied');
    assert.equal((await verdict(uid, 'pay2')).reason, 'LOAN_NOT_ACTIVE');
  });
});

describe('the debt figure follows loans and payments (trigger wiring)', () => {
  it('approving a loan and paying part of it changes the debt on the summary', async () => {
    const uid = newUser();
    await send(uid, 'home_rebuild_1', 'home.rebuild', {});
    await verdict(uid, 'home_rebuild_1');

    await admin((db) => setDoc(doc(db, 'loans/l1'), { farmerId: uid, amount: 1000, status: 'approved' }));
    await until('debt to show 100000 cents', async () => {
      const h = await read(`users/${uid}/home/current`);
      return h && h.tiles.debtCents === 100000 ? h : null;
    });

    await send(uid, 'pay1', 'loan.payment', { id: 'pay1', loanId: 'l1', amount: 250, date: new Date().toISOString() });
    assert.equal((await verdict(uid, 'pay1')).status, 'applied');
    await until('debt to fall to 75000 cents', async () => {
      const h = await read(`users/${uid}/home/current`);
      return h && h.tiles.debtCents === 75000 ? h : null;
    });
  });
});
