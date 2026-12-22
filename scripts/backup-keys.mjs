#!/usr/bin/env node
// Make a district backup key pair offline (migration 0289, docs/design/backups-and-mfa.md).
//   node scripts/backup-keys.mjs [--label "IT safe, sealed envelope"] [--dir /path/to/folder]
// Writes the private key to k12stack-backup-key-<fingerprint>.json (readable only by you) and prints the public key
// and fingerprint. Paste the public key into Core › Backups › Add a key; a second person approves it there.
// Best done on a computer that is not on the network. Anyone with the private key file can open the district's
// backups: keep it offline, and keep a second copy somewhere else (a lost key means backups that can't be opened).
import { writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { makeKeyPair } from '../app/backupcrypto.js';

const arg = (name, fallback) => { const i = process.argv.indexOf(name); return i > 0 && process.argv[i + 1] ? process.argv[i + 1] : fallback; };
const label = arg('--label', 'K12 Stack backup key');
const dir = resolve(arg('--dir', '.'));

const k = await makeKeyPair(label);
const file = join(dir, `k12stack-backup-key-${k.fingerprint}.json`);
writeFileSync(file, k.privateKey + '\n', { mode: 0o600, flag: 'wx' });   // never overwrites
console.log(`Private key: ${file}  (keep it offline, with a second copy somewhere else)`);
console.log(`Fingerprint: ${k.fingerprint}`);
console.log('Public key (paste into Core › Backups › Add a key):');
console.log(k.publicKey);
