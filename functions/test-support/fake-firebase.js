/**
 * A small in-memory stand-in for firebase-admin and firebase-functions, just
 * enough to run the real compiled functions (lib/index.js) in a plain Node
 * test without an emulator.
 *
 * It models what the code relies on, and checks the rules Firestore enforces
 * that are easy to get wrong:
 *  - a transaction may not read after it has written;
 *  - update() on a document that does not exist fails;
 *  - increment() and serverTimestamp() are resolved when the write is applied.
 *
 * It does NOT model security rules, indexes or retries. Those are covered by
 * the emulator tests in functions/emulator.
 */
const Module = require('node:module');

class Ts {
  constructor(ms) { this.ms = ms; }
  toMillis() { return this.ms; }
}

const isSentinel = (v) => v && typeof v === 'object' && (v.__inc !== undefined || v.__server);
const isPlain = (v) => v && typeof v === 'object' && !Array.isArray(v) && !(v instanceof Ts) && !isSentinel(v);

function clone(v) {
  if (v instanceof Ts) return v;
  if (Array.isArray(v)) return v.map(clone);
  if (isPlain(v)) return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, clone(x)]));
  return v;
}

function resolve(existing, value) {
  if (value && value.__inc !== undefined) return (typeof existing === 'number' ? existing : 0) + value.__inc;
  if (value && value.__server) return new Ts(Date.now());
  return clone(value);
}

function setPath(obj, dotted, value) {
  const keys = dotted.split('.');
  let cur = obj;
  for (const k of keys.slice(0, -1)) {
    if (!isPlain(cur[k])) cur[k] = {};
    cur = cur[k];
  }
  const last = keys[keys.length - 1];
  cur[last] = resolve(cur[last], value);
}

function merge(target, patch) {
  for (const [k, v] of Object.entries(patch)) {
    if (isPlain(v)) {
      if (!isPlain(target[k])) target[k] = {};
      merge(target[k], v);
    } else {
      target[k] = resolve(target[k], v);
    }
  }
}

class Ref {
  constructor(db, path) { this.db = db; this.path = path; this.id = path.split('/').pop(); }
  async get() { return this.db._snap(this.path); }
  async set(data, opts) { this.db._set(this.path, data, opts); }
}

class Query {
  constructor(db, collection, filters = []) { this.db = db; this.collection = collection; this.filters = filters; }
  where(field, op, value) {
    if (op !== '==') throw new Error(`fake only supports ==, got ${op}`);
    return new Query(this.db, this.collection, [...this.filters, [field, value]]);
  }
  async get() { return this.db._query(this); }
}

class Tx {
  constructor(db) { this.db = db; this.writes = []; }
  async get(target) {
    if (this.writes.length) throw new Error('A transaction must do all its reads before its writes.');
    return target instanceof Query ? this.db._query(target) : this.db._snap(target.path);
  }
  set(ref, data, opts) { this.writes.push(() => this.db._set(ref.path, data, opts)); return this; }
  update(ref, data) { this.writes.push(() => this.db._update(ref.path, data)); return this; }
}

class FakeDb {
  constructor() { this.docs = new Map(); }
  doc(path) { return new Ref(this, path); }
  collection(name) { return new Query(this, name); }
  async runTransaction(fn) {
    const tx = new Tx(this);
    const result = await fn(tx);
    for (const w of tx.writes) w();
    return result;
  }
  _snap(path) {
    const data = this.docs.get(path);
    return {
      exists: data !== undefined, id: path.split('/').pop(), ref: new Ref(this, path),
      data: () => (data === undefined ? undefined : clone(data)),
    };
  }
  _query(q) {
    const docs = [];
    for (const path of this.docs.keys()) {
      const parts = path.split('/');
      if (parts.length !== 2 || parts[0] !== q.collection) continue;
      const data = this.docs.get(path);
      if (q.filters.every(([f, v]) => data[f] === v)) docs.push(this._snap(path));
    }
    return { docs, size: docs.length, empty: docs.length === 0 };
  }
  _set(path, data, opts) {
    if (opts && opts.merge) {
      const doc = this.docs.get(path) ?? {};
      merge(doc, data);
      this.docs.set(path, doc);
    } else {
      const doc = {};
      merge(doc, data);
      this.docs.set(path, doc);
    }
  }
  _update(path, data) {
    const doc = this.docs.get(path);
    if (!doc) throw new Error(`update() on a document that does not exist: ${path}`);
    for (const [k, v] of Object.entries(data)) setPath(doc, k, v);
  }
  // test helpers
  put(path, data) { this._set(path, data); return this; }
  read(path) { return this.docs.has(path) ? clone(this.docs.get(path)) : undefined; }
}

/** Installs fakes for firebase-admin and firebase-functions and returns the db. */
function install() {
  const db = new FakeDb();
  const firestore = () => db;
  firestore.FieldValue = { increment: (n) => ({ __inc: n }), serverTimestamp: () => ({ __server: true }) };
  firestore.Timestamp = { fromMillis: (ms) => new Ts(ms) };
  const admin = {
    initializeApp: () => {},
    firestore,
    messaging: () => ({ send: async () => {} }),
  };

  // Any chain like functions.runWith(...).firestore.document(...).onCreate(fn)
  // collapses to the handler fn, so a test can call the real handler directly.
  const terminal = new Set(['onCreate', 'onWrite', 'onUpdate', 'onDelete', 'onRun', 'onRequest', 'onCall', 'onPublish']);
  const chain = () => new Proxy(function () {}, {
    get: (_t, prop) => (terminal.has(prop) ? (fn) => fn : chain()),
    apply: () => chain(),
  });

  const original = Module._load;
  Module._load = function (request, ...rest) {
    if (request === 'firebase-admin') return admin;
    if (request === 'firebase-admin/firestore') {
      return { FieldValue: firestore.FieldValue, Timestamp: firestore.Timestamp };
    }
    if (request === 'firebase-functions') return chain();
    return original.call(this, request, ...rest);
  };
  return { db, Ts, restore: () => { Module._load = original; } };
}

module.exports = { install };
