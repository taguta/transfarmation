// The fake must enforce what real Firestore does, or a passing test means nothing.
const test = require('node:test');
const assert = require('node:assert/strict');
const { install } = require('../test-support/fake-firebase');

// Loading a second copy of the fake would replace the module hook; reuse a fresh db only.
const { db } = install();

test('a transaction cannot read after it has written', async () => {
  await assert.rejects(
    db.runTransaction(async (tx) => {
      tx.set(db.doc('a/1'), { x: 1 });
      await tx.get(db.doc('a/2'));
    }),
    /reads before its writes/,
  );
});

test('update() fails on a document that does not exist, and nothing is written', async () => {
  await assert.rejects(
    db.runTransaction(async (tx) => { tx.update(db.doc('a/missing'), { x: 1 }); }),
    /does not exist/,
  );
  assert.equal(db.read('a/missing'), undefined);
});

test('a transaction that throws writes nothing', async () => {
  await assert.rejects(db.runTransaction(async (tx) => {
    tx.set(db.doc('a/3'), { x: 1 });
    throw new Error('boom');
  }), /boom/);
  assert.equal(db.read('a/3'), undefined);
});

test('increment and dotted paths behave like Firestore', async () => {
  db.put('a/4', { tiles: { n: 5 } });
  await db.runTransaction(async (tx) => {
    tx.update(db.doc('a/4'), { 'tiles.n': { __inc: 3 }, 'tiles.m': { __inc: 2 } });
  });
  assert.deepEqual(db.read('a/4').tiles, { n: 8, m: 2 });
});

test('merge-set keeps other keys, plain set replaces the document', async () => {
  db.put('a/5', { keep: 1, tiles: { a: 1, b: 2 } });
  await db.runTransaction(async (tx) => { tx.set(db.doc('a/5'), { tiles: { a: 9 } }, { merge: true }); });
  assert.deepEqual(db.read('a/5'), { keep: 1, tiles: { a: 9, b: 2 } });
  await db.runTransaction(async (tx) => { tx.set(db.doc('a/5'), { tiles: { a: 9 } }); });
  assert.deepEqual(db.read('a/5'), { tiles: { a: 9 } });
});

test('queries match only top-level documents of that collection', async () => {
  db.put('things/1', { owner: 'u' });
  db.put('things/2', { owner: 'v' });
  db.put('things/1/sub/x', { owner: 'u' });
  const snap = await db.collection('things').where('owner', '==', 'u').get();
  assert.deepEqual(snap.docs.map((d) => d.id), ['1']);
});
