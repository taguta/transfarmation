// Run with: npm test   (builds first, then runs node's test runner)
const test = require('node:test');
const assert = require('node:assert/strict');
const c = require('../lib/commands');

const NOW = new Date('2026-11-02T10:00:00Z');
const ledger = (over = {}) => ({
  id: 'e1', type: 'income', category: 'Crop sales', amount: 1200.5,
  note: 'Sold 400 kg', date: '2026-10-30T08:00:00.000Z', groupId: null, ...over,
});

test('ledger.add accepts a normal entry and keeps the fields it needs', () => {
  const r = c.validateLedgerAdd({ ...ledger(), farmerId: 'someone-else', extra: 'x' }, NOW);
  assert.equal(r.ok, true);
  assert.equal(r.value.amount, 1200.5);
  assert.equal(r.value.farmerId, undefined, 'the phone cannot choose the owner');
  assert.equal(r.value.extra, undefined);
});

test('ledger.add rejects bad amounts', () => {
  for (const amount of [0, -5, NaN, Infinity, '100', null, undefined, 2e9]) {
    const r = c.validateLedgerAdd(ledger({ amount }), NOW);
    assert.equal(r.ok, false, `amount ${amount}`);
  }
});

test('ledger.add rounds to cents', () => {
  const r = c.validateLedgerAdd(ledger({ amount: 10.005 + 0.0001 }), NOW);
  assert.equal(r.value.amount, 10.01);
});

test('ledger.add rejects unknown types, long text and odd ids', () => {
  assert.equal(c.validateLedgerAdd(ledger({ type: 'transfer' }), NOW).ok, false);
  assert.equal(c.validateLedgerAdd(ledger({ note: 'x'.repeat(501) }), NOW).ok, false);
  assert.equal(c.validateLedgerAdd(ledger({ category: 'x'.repeat(101) }), NOW).ok, false);
  assert.equal(c.validateLedgerAdd(ledger({ id: 'a/b' }), NOW).ok, false);
  assert.equal(c.validateLedgerAdd(ledger({ id: '' }), NOW).ok, false);
  assert.equal(c.validateLedgerAdd(ledger({ id: '..' }), NOW).ok, false);
  assert.equal(c.validateLedgerAdd(ledger({ id: 'x'.repeat(129) }), NOW).ok, false);
});

test('ledger.add rejects dates that are invalid or far from today', () => {
  assert.equal(c.validateLedgerAdd(ledger({ date: 'not a date' }), NOW).ok, false);
  assert.equal(c.validateLedgerAdd(ledger({ date: '1990-01-01T00:00:00Z' }), NOW).ok, false);
  assert.equal(c.validateLedgerAdd(ledger({ date: '2099-01-01T00:00:00Z' }), NOW).ok, false);
  assert.equal(c.validateLedgerAdd(ledger({ date: 12345 }), NOW).ok, false);
});

test('ledger.add rejects a missing or non-object payload', () => {
  for (const p of [null, undefined, 'x', 5, [], [ledger()]]) {
    assert.equal(c.validateLedgerAdd(p, NOW).ok, false);
  }
});

test('ledger.add keeps a sale group id and rejects an unsafe one', () => {
  assert.equal(c.validateLedgerAdd(ledger({ groupId: 'sale-1' }), NOW).value.groupId, 'sale-1');
  assert.equal(c.validateLedgerAdd(ledger({ groupId: 'a/b' }), NOW).ok, false);
});

test('ledger.void needs only a safe id', () => {
  assert.deepEqual(c.validateLedgerVoid({ id: 'e1', voidedAt: 'x' }).value, { id: 'e1' });
  assert.equal(c.validateLedgerVoid({}).ok, false);
  assert.equal(c.validateLedgerVoid({ id: 'a/b' }).ok, false);
});

const pay = (over = {}) => ({
  id: 'p1', loanId: 'l1', amount: 250, date: '2026-11-01T00:00:00Z', method: 'EcoCash', ...over,
});

test('loan.payment accepts a normal payment', () => {
  const r = c.validateLoanPayment(pay(), NOW);
  assert.equal(r.ok, true);
  assert.equal(r.value.method, 'EcoCash');
});

test('loan.payment rejects zero, negative and missing loan id', () => {
  assert.equal(c.validateLoanPayment(pay({ amount: 0 }), NOW).ok, false);
  assert.equal(c.validateLoanPayment(pay({ amount: -1 }), NOW).ok, false);
  assert.equal(c.validateLoanPayment(pay({ loanId: undefined }), NOW).ok, false);
  assert.equal(c.validateLoanPayment(pay({ loanId: 'a/b' }), NOW).ok, false);
});

const save = (over = {}) => ({
  id: 's1', groupId: 'g1', memberName: 'Tendai', type: 'contribution',
  amount: 20, date: '2026-11-01T00:00:00Z', ...over,
});

test('savings.contribution accepts a contribution and enforces its limit', () => {
  assert.equal(c.validateSavingsContribution(save(), NOW).ok, true);
  assert.equal(c.validateSavingsContribution(save({ amount: 100000 }), NOW).ok, true);
  assert.equal(c.validateSavingsContribution(save({ amount: 100001 }), NOW).ok, false);
});

test('savings.contribution refuses payouts from the app', () => {
  const r = c.validateSavingsContribution(save({ type: 'payout' }), NOW);
  assert.equal(r.ok, false);
  assert.equal(r.code, 'INVALID_TYPE');
});

test('savings.contribution never lets the phone confirm itself', () => {
  const r = c.validateSavingsContribution(save({ isConfirmed: true, memberId: 'other' }), NOW);
  assert.equal(r.value.isConfirmed, undefined);
  assert.equal(r.value.memberId, undefined);
});

test('only approved or disbursed loans can be repaid', () => {
  assert.deepEqual(c.REPAYABLE_LOAN_STATUSES, ['approved', 'disbursed']);
});

test('savings join: needs a group id', () => {
  const { validateSavingsJoin } = require('../lib/commands');
  assert.equal(validateSavingsJoin({ groupId: 'g1' }).ok, true);
  assert.equal(validateSavingsJoin({}).code, 'INVALID_ID');
  assert.equal(validateSavingsJoin({ groupId: 'a/b' }).code, 'INVALID_ID');
  assert.equal(validateSavingsJoin(null).code, 'INVALID_PAYLOAD');
});
