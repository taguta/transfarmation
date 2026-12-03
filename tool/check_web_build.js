// Run before every hosting deploy (see firebase.json). A web build has been seen
// to report success while leaving out files the app cannot start without.
const fs = require('node:fs');
const path = require('node:path');

const root = path.join(__dirname, '..', 'build', 'web');
const required = [
  'index.html',
  'main.dart.js',
  'flutter_bootstrap.js',
  'flutter_service_worker.js',
  'manifest.json',
  'favicon.png',
  'sqflite_sw.js',
  'sqlite3.wasm',
  'assets/FontManifest.json',
  'assets/AssetManifest.bin.json',
];

const missing = required.filter((f) => {
  const p = path.join(root, f);
  return !fs.existsSync(p) || fs.statSync(p).size === 0;
});

if (missing.length) {
  console.error('build/web is incomplete. Missing: ' + missing.join(', '));
  console.error('Run "flutter build web --release" again, then deploy.');
  process.exit(1);
}
console.log('build/web check passed');
