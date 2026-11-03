/**
 * Validation for the commands a phone sends to `users/{uid}/commands/{cmdId}`.
 *
 * Pure functions with no Firebase imports, so they can be unit tested without
 * an emulator. A phone is not trusted: every value is checked here before the
 * Cloud Function writes anything to the ledger, loan payments or savings.
 */

export type Valid<T> = { ok: true; value: T };
export type Invalid = { ok: false; code: string; message: string };
export type Checked<T> = Valid<T> | Invalid;

const bad = (code: string, message: string): Invalid => ({ ok: false, code, message });
const good = <T>(value: T): Valid<T> => ({ ok: true, value });

export const MAX_LEDGER_AMOUNT = 1_000_000_000;
export const MAX_LOAN_PAYMENT = 1_000_000_000;
export const MAX_SAVINGS_CONTRIBUTION = 100_000;

export interface LedgerAdd {
  id: string;
  type: 'income' | 'expense';
  category: string;
  amount: number;
  note: string;
  date: string; // ISO 8601
  groupId: string | null;
}

export interface LedgerVoid {
  id: string;
}

export interface LoanPaymentCmd {
  id: string;
  loanId: string;
  amount: number;
  date: string;
  method: string;
}

export interface SavingsContributionCmd {
  id: string;
  groupId: string;
  memberName: string;
  amount: number;
  date: string;
}

export interface SavingsJoinCmd {
  groupId: string;
}

type Raw = Record<string, unknown>;

function asMap(payload: unknown): Raw | null {
  return payload !== null && typeof payload === 'object' && !Array.isArray(payload)
    ? (payload as Raw)
    : null;
}

/** Document ids: 1-128 characters, no slash (which would change the path). */
function checkId(value: unknown, field: string): Checked<string> {
  if (typeof value !== 'string' || value.length < 1 || value.length > 128) {
    return bad('INVALID_ID', `${field} must be 1 to 128 characters.`);
  }
  if (value.includes('/') || value === '.' || value === '..') {
    return bad('INVALID_ID', `${field} contains characters that are not allowed.`);
  }
  return good(value);
}

/** An amount above zero, rounded to whole cents. */
function checkAmount(value: unknown, max: number, field = 'amount'): Checked<number> {
  if (typeof value !== 'number' || !Number.isFinite(value)) {
    return bad('INVALID_AMOUNT', `${field} must be a number.`);
  }
  const cents = Math.round(value * 100) / 100;
  if (cents <= 0) return bad('INVALID_AMOUNT', `${field} must be more than zero.`);
  if (cents > max) return bad('AMOUNT_TOO_LARGE', `${field} is above the limit of ${max}.`);
  return good(cents);
}

/** A date within ten years either side of [now], returned as ISO text. */
function checkDate(value: unknown, now: Date, field = 'date'): Checked<string> {
  if (typeof value !== 'string') return bad('INVALID_DATE', `${field} must be a date.`);
  const t = Date.parse(value);
  if (!Number.isFinite(t)) return bad('INVALID_DATE', `${field} is not a valid date.`);
  const tenYears = 10 * 365 * 24 * 3600 * 1000;
  if (Math.abs(t - now.getTime()) > tenYears) {
    return bad('INVALID_DATE', `${field} is too far from today.`);
  }
  return good(new Date(t).toISOString());
}

function checkText(value: unknown, max: number, field: string, required = false): Checked<string> {
  if (value === undefined || value === null) {
    return required ? bad('INVALID_TEXT', `${field} is required.`) : good('');
  }
  if (typeof value !== 'string') return bad('INVALID_TEXT', `${field} must be text.`);
  const text = value.trim();
  if (required && text.length === 0) return bad('INVALID_TEXT', `${field} is required.`);
  if (text.length > max) return bad('INVALID_TEXT', `${field} is longer than ${max} characters.`);
  return good(text);
}

export function validateLedgerAdd(payload: unknown, now = new Date()): Checked<LedgerAdd> {
  const p = asMap(payload);
  if (!p) return bad('INVALID_PAYLOAD', 'The ledger entry is missing.');

  const id = checkId(p.id, 'id');
  if (!id.ok) return id;
  if (p.type !== 'income' && p.type !== 'expense') {
    return bad('INVALID_TYPE', 'type must be income or expense.');
  }
  const category = checkText(p.category, 100, 'category');
  if (!category.ok) return category;
  const amount = checkAmount(p.amount, MAX_LEDGER_AMOUNT);
  if (!amount.ok) return amount;
  const note = checkText(p.note, 500, 'note');
  if (!note.ok) return note;
  const date = checkDate(p.date, now);
  if (!date.ok) return date;

  let groupId: string | null = null;
  if (p.groupId !== undefined && p.groupId !== null) {
    const g = checkId(p.groupId, 'groupId');
    if (!g.ok) return g;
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

export function validateLedgerVoid(payload: unknown): Checked<LedgerVoid> {
  const p = asMap(payload);
  if (!p) return bad('INVALID_PAYLOAD', 'The ledger entry is missing.');
  const id = checkId(p.id, 'id');
  if (!id.ok) return id;
  return good({ id: id.value });
}

export function validateLoanPayment(payload: unknown, now = new Date()): Checked<LoanPaymentCmd> {
  const p = asMap(payload);
  if (!p) return bad('INVALID_PAYLOAD', 'The payment is missing.');

  const id = checkId(p.id, 'id');
  if (!id.ok) return id;
  const loanId = checkId(p.loanId, 'loanId');
  if (!loanId.ok) return loanId;
  const amount = checkAmount(p.amount, MAX_LOAN_PAYMENT);
  if (!amount.ok) return amount;
  const date = checkDate(p.date, now);
  if (!date.ok) return date;
  const method = checkText(p.method, 50, 'method');
  if (!method.ok) return method;

  return good({
    id: id.value,
    loanId: loanId.value,
    amount: amount.value,
    date: date.value,
    method: method.value,
  });
}

export function validateSavingsContribution(
  payload: unknown,
  now = new Date(),
): Checked<SavingsContributionCmd> {
  const p = asMap(payload);
  if (!p) return bad('INVALID_PAYLOAD', 'The contribution is missing.');

  const id = checkId(p.id, 'id');
  if (!id.ok) return id;
  const groupId = checkId(p.groupId, 'groupId');
  if (!groupId.ok) return groupId;
  if (p.type !== undefined && p.type !== 'contribution') {
    return bad('INVALID_TYPE', 'Only contributions can be recorded from the app.');
  }
  const amount = checkAmount(p.amount, MAX_SAVINGS_CONTRIBUTION);
  if (!amount.ok) return amount;
  const date = checkDate(p.date, now);
  if (!date.ok) return date;
  const memberName = checkText(p.memberName, 100, 'memberName');
  if (!memberName.ok) return memberName;

  return good({
    id: id.value,
    groupId: groupId.value,
    memberName: memberName.value,
    amount: amount.value,
    date: date.value,
  });
}

export function validateSavingsJoin(payload: unknown): Checked<SavingsJoinCmd> {
  const p = asMap(payload);
  if (!p) return bad('INVALID_PAYLOAD', 'The request to join is missing.');
  const groupId = checkId(p.groupId, 'groupId');
  if (!groupId.ok) return groupId;
  return good({ groupId: groupId.value });
}

/** Loan statuses on which a farmer may record a repayment. */
export const REPAYABLE_LOAN_STATUSES = ['approved', 'disbursed'];
