// The nightly full copy (scripts/full-backup.sh, .github/workflows/nightly-full-backup.yml). The workflow's promises
// are checked here as text, because it only runs on main with the founder's secrets; the restore test
// (core/tests/full-backup-restore.sh) runs too when a database it can dump is at hand.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { execFileSync, spawnSync } from 'node:child_process';

const wf = readFileSync('.github/workflows/nightly-full-backup.yml', 'utf8');
const sh = readFileSync('scripts/full-backup.sh', 'utf8');
const steps = wf.split(/\n      - /);

test('the workflow runs nightly from main only, in the backups environment, with read-only repository access', () => {
  assert.match(wf, /schedule:\n\s+- cron: '\d+ \d+ \* \* \*'/);
  assert.match(wf, /workflow_dispatch:/);
  assert.match(wf, /permissions:\n  contents: read\n/);
  assert.doesNotMatch(wf, /contents: write|id-token|actions: write/);
  assert.match(wf, /if: github\.ref == 'refs\/heads\/main' && github\.repository == 'k12stack\/k12-stack'/);
  assert.match(wf, /environment: backups/);
});

test('the Supabase CLI is pinned to one version and its telemetry is off', () => {
  const v = /SUPABASE_CLI_VERSION: (\S+)/.exec(wf)?.[1];
  assert.match(v ?? '', /^\d+\.\d+\.\d+$/);
  assert.doesNotMatch(wf, /supabase@latest|version: latest/);
  assert.match(wf, /telemetry disable/);
});

test('secrets reach steps only through env, never inline in a command, and nothing turns on command echo', () => {
  for (const s of steps) {
    const run = s.split(/\n\s+run: \|?/)[1] ?? '';
    assert.doesNotMatch(run, /\$\{\{\s*secrets\./, 'a secret is written straight into a command');
  }
  assert.doesNotMatch(wf + sh, /set -x|set -o xtrace|ACTIONS_STEP_DEBUG/);
});

test('the copy is checked with the throwaway drill key before anything is uploaded, and only to a private repository', () => {
  const drill = wf.indexOf('full-backup-verify.mjs'), upload = wf.indexOf('gh release create');
  assert.ok(drill > 0 && upload > drill);
  assert.ok(wf.indexOf('.private') > 0 && wf.indexOf('.private') < wf.indexOf('bash scripts/full-backup.sh'));
  assert.match(wf, /BACKUP_REPO" != "\$GITHUB_REPOSITORY"/);
  assert.match(wf, /head -n 14 all\.txt/);
  assert.match(wf, /find "\$w\/drill" "\$w\/keys" -mindepth 1 -delete/);
});

test('full-backup.sh keeps the connection string out of the log, cleans up, and seals what the manifest lists', () => {
  assert.doesNotMatch(sh, /echo[^\n]*\$DB_URL/);
  assert.match(sh, /trap tidy EXIT/);
  assert.match(sh, /umask 077/);
  const tarred = /tar -czf - (.+?) \\/.exec(sh)[1].split(' ');
  const parts = JSON.parse(/const PARTS = (\[.*?\]);/.exec(readFileSync('scripts/full-backup-manifest.mjs', 'utf8'))[1].replaceAll("'", '"'));
  for (const p of [...parts, 'MANIFEST.json', 'files']) assert.ok(tarred.includes(p), `${p} is not in the sealed tar`);
  assert.match(sh, /--remote="\$DB_URL"/);
});

test('the restore test passes where a database it can dump is at hand', (t) => {
  const has = (cmd, args) => spawnSync(cmd, args, { stdio: 'ignore' }).status === 0;
  if (!process.env.PGHOST || !has('psql', ['-X', '-tAc', 'select 1', '-d', 'postgres'])) return t.skip('no database');
  const server = Number(execFileSync('psql', ['-X', '-tAc', 'show server_version_num', '-d', 'postgres']).toString().trim().slice(0, 2));
  const client = Number(/(\d+)/.exec(execFileSync('pg_dump', ['--version']).toString())[1]);
  if (client < server) return t.skip(`pg_dump ${client} can't dump Postgres ${server}`);
  const out = execFileSync('bash', ['core/tests/full-backup-restore.sh'], { encoding: 'utf8' });
  assert.match(out, /^ok: restored \d+ tables/m);
});
