/**
 * The arithmetic behind `users/{uid}/home/current`, the server-built summary
 * the home screen reads. Pure functions with no Firebase imports so they can
 * be unit tested.
 *
 * All money is whole cents (integers), so adding and removing entries many
 * times can never drift the way decimal increments can.
 */

export interface Tiles {
  cashInCents: number;
  cashOutCents: number;
  debtCents: number;
  activeLoans: number;
  entries: number;
}

export const REBUILD_MIN_INTERVAL_MS = 10 * 60 * 1000;

export const toCents = (amount: number): number => Math.round(amount * 100);

export interface LedgerLine {
  type: string;
  amount: number;
  voidedAt?: unknown;
}

/** What one ledger line adds to (sign 1) or removes from (sign -1) the tiles. */
export function ledgerDelta(
  type: 'income' | 'expense',
  amount: number,
  sign: 1 | -1,
): Pick<Tiles, 'cashInCents' | 'cashOutCents' | 'entries'> {
  const cents = toCents(amount) * sign;
  return {
    cashInCents: type === 'income' ? cents : 0,
    cashOutCents: type === 'expense' ? cents : 0,
    entries: sign,
  };
}

/** Cash tiles from scratch: every line that has not been voided. */
export function sumLedger(lines: LedgerLine[]): Pick<Tiles, 'cashInCents' | 'cashOutCents' | 'entries'> {
  let cashIn = 0;
  let cashOut = 0;
  let entries = 0;
  for (const l of lines) {
    if (l.voidedAt) continue;
    if (typeof l.amount !== 'number' || !Number.isFinite(l.amount)) continue;
    if (l.type === 'income') cashIn += toCents(l.amount);
    else if (l.type === 'expense') cashOut += toCents(l.amount);
    else continue;
    entries += 1;
  }
  return { cashInCents: cashIn, cashOutCents: cashOut, entries };
}

export interface LoanLine {
  id: string;
  amount: number;
  status: string;
}
export interface PaymentLine {
  loanId: string;
  amount: number;
}

const ACTIVE = ['approved', 'disbursed'];

/**
 * What the farmer still owes: for each approved or disbursed loan, the amount
 * minus the payments recorded against it, never below zero for one loan so an
 * overpayment on one cannot hide what is owed on another.
 */
export function computeDebt(
  loans: LoanLine[],
  payments: PaymentLine[],
): Pick<Tiles, 'debtCents' | 'activeLoans'> {
  const paid = new Map<string, number>();
  for (const p of payments) {
    if (typeof p.amount !== 'number' || !Number.isFinite(p.amount)) continue;
    paid.set(p.loanId, (paid.get(p.loanId) ?? 0) + toCents(p.amount));
  }
  let debt = 0;
  let active = 0;
  for (const l of loans) {
    if (!ACTIVE.includes(l.status)) continue;
    if (typeof l.amount !== 'number' || !Number.isFinite(l.amount)) continue;
    active += 1;
    debt += Math.max(0, toCents(l.amount) - (paid.get(l.id) ?? 0));
  }
  return { debtCents: debt, activeLoans: active };
}

/** Whether a rebuild is allowed now, given when the last one finished. */
export function rebuildAllowed(lastRebuildMs: number | null, nowMs: number): boolean {
  return lastRebuildMs === null || nowMs - lastRebuildMs >= REBUILD_MIN_INTERVAL_MS;
}
