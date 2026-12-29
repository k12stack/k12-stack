// The network collector (collector/k12_netscan.py): on Manual it waits for a person instead of scanning each time its container restarts,
// it goes to the district's own address, and the SNMP version set in K12 Stack decides which credentials it uses (0786).
import test from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const dir = fileURLToPath(new URL('../../collector', import.meta.url));
const run = (code, env = {}) => { const r = spawnSync('python3', ['-c', `import sys, json, os, tempfile\nsys.path.insert(0, ${JSON.stringify(dir)})\nsys.dont_write_bytecode = True\n${code}`], { encoding: 'utf8', env: { PATH: process.env.PATH, ...env } });
  return { out: r.stdout.trim().split('\n').at(-1), err: r.stderr }; };
const STATE = `f = tempfile.mkdtemp() + '/c.json'\nos.environ['K12_STATE'] = f\njson.dump({'collector_id': 'x', 'secret': 'y'%s}, open(f, 'w'))\nimport k12_netscan as k\n`;

test('on Manual the collector checks in and scans nothing, and --once scans', () => {
  const code = args => STATE.replace('%s', '') + `
seen = []
k.call = lambda m, p, body=None, cred=None: seen.append(m + p) or {'ranges': ['10.0.0.0/30'], 'schedule': 'Manual', 'snmp_version': 'v3'}
k.probe = lambda ip, a: seen.append('probe') and None
class Stop(Exception): pass
def nap(s): seen.append(s); raise Stop()
k.time.sleep = nap
sys.argv = ['x'${args}]
try: k.main()
except Stop: pass
print(json.dumps(seen))`;
  assert.deepEqual(JSON.parse(run(code('')).out), ['GET/config', 3600]);
  assert.deepEqual(JSON.parse(run(code(", '--once'")).out), ['GET/config', 'probe', 'probe', 'POST/report']);
});
test('it reports to the address it was set up with, and will not enroll without one', () => {
  const code = STATE.replace('%s', ", 'endpoint': 'https://district.example/functions/v1/net-collector'") + `
k.scan = lambda c, cfg: None
k.call = lambda *a, **b: {'schedule': 'Daily'}
sys.argv = ['x', '--once']
k.main()
print(k.ENDPOINT)`;
  assert.equal(run(code).out, 'https://district.example/functions/v1/net-collector');
  assert.match(run(STATE.replace('%s', '') + "sys.argv = ['x', '--enroll', 'ABCD-EFGH-JKLM']\nk.main()").err, /Set K12_ENDPOINT/);
});
test('the SNMP version set in K12 Stack picks the credentials, and v2c is never a fallback', () => {
  const env = { K12_SNMP_COMMUNITY: 'c' }, both = { ...env, K12_SNMP_USER: 'u', K12_SNMP_AUTH_PASS: 'a' };
  const ask = (v, e) => run(`import k12_netscan as k\nprint(json.dumps(k.snmp_args('${v}')))`, e).out;
  assert.equal(ask('v3', env), 'null');
  assert.equal(JSON.parse(ask('v2c', both))[0], '-v2c');
  assert.equal(JSON.parse(ask('v3', both))[0], '-v3');
});
