"use strict";
/**
 * Validation for the commands a phone sends to `users/{uid}/commands/{cmdId}`.
 *
 * Pure functions with no Firebase imports, so they can be unit tested without
 * an emulator. A phone is not trusted: every value is checked here before the
 * Cloud Function writes anything to the ledger, loan payments or savings.
 */
Object.defineProperty(exports, "__esModule", { value: true });
exports.REPAYABLE_LOAN_STATUSES = exports.validateSavingsJoin = exports.validateSavingsContribution = exports.validateLoanPayment = exports.validateLedgerVoid = exports.validateLedgerAdd = exports.MAX_SAVINGS_CONTRIBUTION = exports.MAX_LOAN_PAYMENT = exports.MAX_LEDGER_AMOUNT = void 0;
const bad = (code, message) => ({ ok: false, code, message });
const good = (value) => ({ ok: true, value });
exports.MAX_LEDGER_AMOUNT = 1000000000;
exports.MAX_LOAN_PAYMENT = 1000000000;
exports.MAX_SAVINGS_CONTRIBUTION = 100000;
function asMap(payload) {
    return payload !== null && typeof payload === 'object' && !Array.isArray(payload)
        ? payload
        : null;
}
/** Document ids: 1-128 characters, no slash (which would change the path). */
function checkId(value, field) {
    if (typeof value !== 'string' || value.length < 1 || value.length > 128) {
        return bad('INVALID_ID', `${field} must be 1 to 128 characters.`);
    }
    if (value.includes('/') || value === '.' || value === '..') {
        return bad('INVALID_ID', `${field} contains characters that are not allowed.`);
    }
    return good(value);
}
/** An amount above zero, rounded to whole cents. */
function checkAmount(value, max, field = 'amount') {
    if (typeof value !== 'number' || !Number.isFinite(value)) {
        return bad('INVALID_AMOUNT', `${field} must be a number.`);
    }
    const cents = Math.round(value * 100) / 100;
    if (cents <= 0)
        return bad('INVALID_AMOUNT', `${field} must be more than zero.`);
    if (cents > max)
        return bad('AMOUNT_TOO_LARGE', `${field} is above the limit of ${max}.`);
    return good(cents);
}
/** A date within ten years either side of [now], returned as ISO text. */
function checkDate(value, now, field = 'date') {
    if (typeof value !== 'string')
        return bad('INVALID_DATE', `${field} must be a date.`);
    const t = Date.parse(value);
    if (!Number.isFinite(t))
        return bad('INVALID_DATE', `${field} is not a valid date.`);
    const tenYears = 10 * 365 * 24 * 3600 * 1000;
    if (Math.abs(t - now.getTime()) > tenYears) {
        return bad('INVALID_DATE', `${field} is too far from today.`);
    }
    return good(new Date(t).toISOString());
}
function checkText(value, max, field, required = false) {
    if (value === undefined || value === null) {
        return required ? bad('INVALID_TEXT', `${field} is required.`) : good('');
    }
    if (typeof value !== 'string')
        return bad('INVALID_TEXT', `${field} must be text.`);
    const text = value.trim();
    if (required && text.length === 0)
        return bad('INVALID_TEXT', `${field} is required.`);
    if (text.length > max)
        return bad('INVALID_TEXT', `${field} is longer than ${max} characters.`);
    return good(text);
}
function validateLedgerAdd(payload, now = new Date()) {
    const p = asMap(payload);
    if (!p)
        return bad('INVALID_PAYLOAD', 'The ledger entry is missing.');
    const id = checkId(p.id, 'id');
    if (!id.ok)
        return id;
    if (p.type !== 'income' && p.type !== 'expense') {
        return bad('INVALID_TYPE', 'type must be income or expense.');
    }
    const category = checkText(p.category, 100, 'category');
    if (!category.ok)
        return category;
    const amount = checkAmount(p.amount, exports.MAX_LEDGER_AMOUNT);
    if (!amount.ok)
        return amount;
    const note = checkText(p.note, 500, 'note');
    if (!note.ok)
        return note;
    const date = checkDate(p.date, now);
    if (!date.ok)
        return date;
    let groupId = null;
    if (p.groupId !== undefined && p.groupId !== null) {
        const g = checkId(p.groupId, 'groupId');
        if (!g.ok)
            return g;
        groupId = g.value;
    }
    return good({
        id: id.value,
        type: p.type,
        category: category.value,
        amount: amount.value,
        note: note.value,
        date: date.value,
        groupId,
    });
}
exports.validateLedgerAdd = validateLedgerAdd;
function validateLedgerVoid(payload) {
    const p = asMap(payload);
    if (!p)
        return bad('INVALID_PAYLOAD', 'The ledger entry is missing.');
    const id = checkId(p.id, 'id');
    if (!id.ok)
        return id;
    return good({ id: id.value });
}
exports.validateLedgerVoid = validateLedgerVoid;
function validateLoanPayment(payload, now = new Date()) {
    const p = asMap(payload);
    if (!p)
        return bad('INVALID_PAYLOAD', 'The payment is missing.');
    const id = checkId(p.id, 'id');
    if (!id.ok)
        return id;
    const loanId = checkId(p.loanId, 'loanId');
    if (!loanId.ok)
        return loanId;
    const amount = checkAmount(p.amount, exports.MAX_LOAN_PAYMENT);
    if (!amount.ok)
        return amount;
    const date = checkDate(p.date, now);
    if (!date.ok)
        return date;
    const method = checkText(p.method, 50, 'method');
    if (!method.ok)
        return method;
    return good({
        id: id.value,
        loanId: loanId.value,
        amount: amount.value,
        date: date.value,
        method: method.value,
    });
}
exports.validateLoanPayment = validateLoanPayment;
function validateSavingsContribution(payload, now = new Date()) {
    const p = asMap(payload);
    if (!p)
        return bad('INVALID_PAYLOAD', 'The contribution is missing.');
    const id = checkId(p.id, 'id');
    if (!id.ok)
        return id;
    const groupId = checkId(p.groupId, 'groupId');
    if (!groupId.ok)
        return groupId;
    if (p.type !== undefined && p.type !== 'contribution') {
        return bad('INVALID_TYPE', 'Only contributions can be recorded from the app.');
    }
    const amount = checkAmount(p.amount, exports.MAX_SAVINGS_CONTRIBUTION);
    if (!amount.ok)
        return amount;
    const date = checkDate(p.date, now);
    if (!date.ok)
        return date;
    const memberName = checkText(p.memberName, 100, 'memberName');
    if (!memberName.ok)
        return memberName;
    return good({
        id: id.value,
        groupId: groupId.value,
        memberName: memberName.value,
        amount: amount.value,
        date: date.value,
    });
}
exports.validateSavingsContribution = validateSavingsContribution;
function validateSavingsJoin(payload) {
    const p = asMap(payload);
    if (!p)
        return bad('INVALID_PAYLOAD', 'The request to join is missing.');
    const groupId = checkId(p.groupId, 'groupId');
    if (!groupId.ok)
        return groupId;
    return good({ groupId: groupId.value });
}
exports.validateSavingsJoin = validateSavingsJoin;
/** Loan statuses on which a farmer may record a repayment. */
exports.REPAYABLE_LOAN_STATUSES = ['approved', 'disbursed'];
//# sourceMappingURL=commands.js.map