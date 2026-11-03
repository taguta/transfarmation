const test = require('node:test');
const assert = require('node:assert/strict');
const h = require('../lib/home');

test('ledgerDelta puts income in cashIn and expense in cashOut, in whole cents', () => {
  assert.deepEqual(h.ledgerDelta('income', 12.34, 1), { cashInCents: 1234, cashOutCents: 0, entries: 1 });
  assert.deepEqual(h.ledgerDelta('expense', 5, 1), { cashInCents: 0, cashOutCents: 500, entries: 1 });
});

test('a void is the exact reverse of the add', () => {
  const add = h.ledgerDelta('income', 19.99, 1);
  const rem = h.ledgerDelta('income', 19.99, -1);
  assert.equal(add.cashInCents + rem.cashInCents, 0);
  assert.equal(add.entries + rem.entries, 0);
});

test('cents never drift the way decimals do', () => {
  // 0.1 + 0.2 !== 0.3 in floating point; in cents it is exact.
  let total = 0;
  for (const a of [0.1, 0.2]) total += h.ledgerDelta('income', a, 1).cashInCents;
  assert.equal(total, 30);
  let many = 0;
  for (let i = 0; i < 1000; i++) many += h.ledgerDelta('income', 0.1, 1).cashInCents;
  assert.equal(many, 10000);
});

test('sumLedger skips voided lines and anything malformed', () => {
  const r = h.sumLedger([
    { type: 'income', amount: 100 },
    { type: 'income', amount: 50.5, voidedAt: '2026-11-01' },
    { type: 'expense', amount: 30.25 },
    { type: 'transfer', amount: 999 },
    { type: 'expense', amount: NaN },
    { type: 'expense', amount: 'x' },
  ]);
  assert.deepEqual(r, { cashInCents: 10000, cashOutCents: 3025, entries: 2 });
});

test('sumLedger of nothing is zero', () => {
  assert.deepEqual(h.sumLedger([]), { cashInCents: 0, cashOutCents: 0, entries: 0 });
});

test('rebuild gives the same totals as adding every line one by one', () => {
  const lines = [
    { type: 'income', amount: 1200.5 }, { type: 'expense', amount: 300.1 },
    { type: 'expense', amount: 0.99 }, { type: 'income', amount: 75 },
  ];
  const one = lines.reduce((t, l) => {
    const d = h.ledgerDelta(l.type, l.amount, 1);
    return { cashInCents: t.cashInCents + d.cashInCents, cashOutCents: t.cashOutCents + d.cashOutCents, entries: t.entries + d.entries };
  }, { cashInCents: 0, cashOutCents: 0, entries: 0 });
  assert.deepEqual(h.sumLedger(lines), one);
});

test('computeDebt: amount minus payments for approved and disbursed loans only', () => {
  const r = h.computeDebt(
    [
      { id: 'a', amount: 1000, status: 'approved' },
      { id: 'b', amount: 500, status: 'disbursed' },
      { id: 'c', amount: 9999, status: 'pending' },
      { id: 'd', amount: 9999, status: 'rejected' },
      { id: 'e', amount: 9999, status: 'completed' },
    ],
    [{ loanId: 'a', amount: 250.25 }, { loanId: 'a', amount: 100 }, { loanId: 'c', amount: 5 }],
  );
  assert.deepEqual(r, { debtCents: 64975 + 50000, activeLoans: 2 });
});

test('computeDebt: an overpaid loan cannot hide what is owed on another', () => {
  const r = h.computeDebt(
    [{ id: 'a', amount: 100, status: 'approved' }, { id: 'b', amount: 300, status: 'approved' }],
    [{ loanId: 'a', amount: 500 }],
  );
  assert.equal(r.debtCents, 30000);
});

test('computeDebt with no loans owes nothing', () => {
  assert.deepEqual(h.computeDebt([], []), { debtCents: 0, activeLoans: 0 });
});

test('rebuild is allowed the first time and then at most every ten minutes', () => {
  const t = Date.UTC(2026, 10, 2, 12, 0, 0);
  assert.equal(h.rebuildAllowed(null, t), true);
  assert.equal(h.rebuildAllowed(t - 60_000, t), false);
  assert.equal(h.rebuildAllowed(t - 9 * 60_000, t), false);
  assert.equal(h.rebuildAllowed(t - 10 * 60_000, t), true);
});
