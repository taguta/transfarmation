"use strict";
/**
 * The arithmetic behind `users/{uid}/home/current`, the server-built summary
 * the home screen reads. Pure functions with no Firebase imports so they can
 * be unit tested.
 *
 * All money is whole cents (integers), so adding and removing entries many
 * times can never drift the way decimal increments can.
 */
Object.defineProperty(exports, "__esModule", { value: true });
exports.rebuildAllowed = exports.computeDebt = exports.sumLedger = exports.ledgerDelta = exports.toCents = exports.REBUILD_MIN_INTERVAL_MS = void 0;
exports.REBUILD_MIN_INTERVAL_MS = 10 * 60 * 1000;
const toCents = (amount) => Math.round(amount * 100);
exports.toCents = toCents;
/** What one ledger line adds to (sign 1) or removes from (sign -1) the tiles. */
function ledgerDelta(type, amount, sign) {
    const cents = (0, exports.toCents)(amount) * sign;
    return {
        cashInCents: type === 'income' ? cents : 0,
        cashOutCents: type === 'expense' ? cents : 0,
        entries: sign,
    };
}
exports.ledgerDelta = ledgerDelta;
/** Cash tiles from scratch: every line that has not been voided. */
function sumLedger(lines) {
    let cashIn = 0;
    let cashOut = 0;
    let entries = 0;
    for (const l of lines) {
        if (l.voidedAt)
            continue;
        if (typeof l.amount !== 'number' || !Number.isFinite(l.amount))
            continue;
        if (l.type === 'income')
            cashIn += (0, exports.toCents)(l.amount);
        else if (l.type === 'expense')
            cashOut += (0, exports.toCents)(l.amount);
        else
            continue;
        entries += 1;
    }
    return { cashInCents: cashIn, cashOutCents: cashOut, entries };
}
exports.sumLedger = sumLedger;
const ACTIVE = ['approved', 'disbursed'];
/**
 * What the farmer still owes: for each approved or disbursed loan, the amount
 * minus the payments recorded against it, never below zero for one loan so an
 * overpayment on one cannot hide what is owed on another.
 */
function computeDebt(loans, payments) {
    var _a, _b;
    const paid = new Map();
    for (const p of payments) {
        if (typeof p.amount !== 'number' || !Number.isFinite(p.amount))
            continue;
        paid.set(p.loanId, ((_a = paid.get(p.loanId)) !== null && _a !== void 0 ? _a : 0) + (0, exports.toCents)(p.amount));
    }
    let debt = 0;
    let active = 0;
    for (const l of loans) {
        if (!ACTIVE.includes(l.status))
            continue;
        if (typeof l.amount !== 'number' || !Number.isFinite(l.amount))
            continue;
        active += 1;
        debt += Math.max(0, (0, exports.toCents)(l.amount) - ((_b = paid.get(l.id)) !== null && _b !== void 0 ? _b : 0));
    }
    return { debtCents: debt, activeLoans: active };
}
exports.computeDebt = computeDebt;
/** Whether a rebuild is allowed now, given when the last one finished. */
function rebuildAllowed(lastRebuildMs, nowMs) {
    return lastRebuildMs === null || nowMs - lastRebuildMs >= exports.REBUILD_MIN_INTERVAL_MS;
}
exports.rebuildAllowed = rebuildAllowed;
//# sourceMappingURL=home.js.map