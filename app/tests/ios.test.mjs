// The iPhone app (ios/) is only an interface, like the web App. These checks read its source and fail when it
// reaches for more than the web App may, when a Siri shortcut could run on a locked phone, or when something
// that must never be in the repository is.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync, statSync, existsSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const root = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const ios = join(root, 'ios');
const read = (p) => readFileSync(join(root, p), 'utf8');

function files(dir, ext) {
  const out = [];
  for (const name of readdirSync(dir)) {
    const full = join(dir, name);
    if (statSync(full).isDirectory()) out.push(...files(full, ext));
    else if (name.endsWith(ext)) out.push(full);
  }
  return out;
}

const code = (text) => text.replace(/^\s*\/\/.*$/gm, '');
const swift = files(ios, '.swift');
const appSwift = swift.filter((f) => f.includes('/K12Stack/'));
const sourceSwift = swift.filter((f) => !f.includes('/Tests/'));

// What the web App may call (0226 added the answers), the demo people list (0227), and the stacks' own functions
// the web App's stack screens call to do the work: the phone does the work itself instead of opening the web.
// Each of them checks the person's role and access on the server; the phone holds no rule.
const MAY_CALL = [
  'whoami', 'check_sign_in', 'switch_hat', 'demo_people', 'start_demo', 'end_demo',
  'my_work', 'my_work_review', 'my_measures', 'my_processes', 'process_step', 'my_answers', 'answer_step',
  'ai_check',
  // Work Orders (0004, 0227)
  'my_work_orders', 'work_order_card', 'update_work_order', 'issue_part',
  // Human Resource leave decisions (0019)
  'approve_absence', 'deny_absence',
  // Finance approvals (0003, 0086, 0091): the decision card's Approve, Hold (send back) and Decline
  'approve_requisition', 'decide_requisition', 'approve_invoice',
  // Mileage the phone tracks (0133, 0230): only the day's date, miles and description, after the person approves it
  'my_mileage', 'log_tracked_mileage', 'submit_expense_report',
];

test('the phone calls only the server functions the App may call', () => {
  const server = read('ios/Packages/K12StackCore/Sources/K12StackCore/Server.swift');
  const body = server.match(/enum ServerCall[^{]*\{([\s\S]*?)\n\}/);
  assert.ok(body, 'ServerCall is missing');
  const names = [...body[1].matchAll(/^\s*case\s+(.+)$/gm)]
    .flatMap((m) => m[1].split(',').map((s) => s.trim()).filter(Boolean));
  assert.ok(names.length >= 8, 'the server functions were not found');
  for (const name of names) assert.ok(MAY_CALL.includes(name), `${name} is not a function the App may call`);
  // Every one of them is a function the database really publishes, once the answers migration is in.
  const surface = JSON.parse(read('core/tests/api_surface.json'));
  const published = new Set(JSON.stringify(surface).match(/[a-z_][a-z0-9_]*/g));
  const arriving = new Set(['my_answers', 'answer_step']);
  for (const name of names) {
    assert.ok(published.has(name) || arriving.has(name), `${name} is not a published server function`);
  }
});

test('the network is reached in one place only', () => {
  for (const file of sourceSwift) {
    if (file.endsWith('/Services/Backend.swift')) continue;
    const text = readFileSync(file, 'utf8');
    assert.ok(!/URLSession\b|\.data\(for:|\.dataTask\(/.test(text), `${file} talks to the network outside Backend`);
  }
  const backend = read('ios/K12Stack/Services/Backend.swift');
  assert.ok(/URLSessionConfiguration\.ephemeral/.test(backend), 'Backend must not cache replies on the phone');
});

test('the phone reads no table: everything comes from a server function', () => {
  for (const file of sourceSwift) {
    const text = readFileSync(file, 'utf8');
    const tables = [...text.matchAll(/rest\/v1\/([a-z_]+)/g)].map((m) => m[1]).filter((t) => t !== 'rpc');
    assert.deepEqual(tables, [], `${file} reads a table`);
  }
});

test('Apple Intelligence asks the district first and never sends what was said', () => {
  const ai = read('ios/K12Stack/Services/AppleIntelligence.swift');
  assert.ok(/districtRefusal\(\.navigate\)/.test(ai) && /districtRefusal\(\.troubleshoot\)/.test(ai), 'each use asks ai_check first');
  const core = read('ios/Packages/K12StackCore/Sources/K12StackCore/Navigate.swift');
  const args = core.match(/func checkArgs[\s\S]*?\n    \}/);
  assert.ok(args, 'checkArgs is missing');
  assert.ok(!/said|sentence|prompt|title|detail/.test(args[0]), 'the check must not carry what the person said');
  const vendors = read('supabase/seed/demo_learning.sql');
  assert.ok(vendors.includes(`'Apple Intelligence on this device'`), 'the demo district approves the phone model by name');
  assert.ok(core.includes('"Apple Intelligence on this device"'), 'the phone asks under the approved name');
});

test('every Siri shortcut needs an unlocked phone and none opens the app', () => {
  let found = 0;
  for (const file of appSwift) {
    const text = readFileSync(file, 'utf8');
    const parts = text.split(/\bstruct\s+(\w+)\s*:\s*AppIntent\b/);
    for (let i = 1; i < parts.length; i += 2) {
      found += 1;
      const name = parts[i];
      const body = parts[i + 1].split(/\n\}\n/)[0];
      assert.ok(/authenticationPolicy[^\n]*\.requiresAuthentication/.test(body), `${name} can run on a locked phone`);
      assert.ok(!/openAppWhenRun/.test(body), `${name} opens the app`);
    }
  }
  assert.ok(found >= 4, 'the Siri shortcuts are missing');
});

test('a request is sent by voice only after the read-back is confirmed', () => {
  const text = read('ios/K12Stack/Intents/Conversation.swift');
  const confirm = text.indexOf('requestConfirmation(');
  const send = text.indexOf('assistant.send(');
  const waits = text.indexOf('try await confirm(');
  assert.ok(confirm > 0 && waits > 0 && send > waits, 'the send must come after the confirmation');
  assert.ok(!/try\?\s*await confirm\(/.test(text), 'a refused confirmation must stop the request');
  assert.equal(text.split('assistant.send(').length - 1, 1, 'there is one place a voice request is sent');
  for (const file of appSwift) {
    if (file.endsWith('/Intents/Conversation.swift') || file.endsWith('/App/AppModel.swift')) continue;
    assert.ok(!/\.send\(\s*pending|assistant\.send\(/.test(readFileSync(file, 'utf8')), `${file} sends a request`);
  }
});

test('no address, key or team is committed, and the generated project is not', () => {
  const config = read('ios/Config/Signing.xcconfig');
  for (const name of ['K12STACK_TEAM_ID', 'K12_SERVER_URL', 'K12_SERVER_KEY', 'K12_WEB_URL',
    'K12_DEMO_SERVER_URL', 'K12_DEMO_SERVER_KEY', 'K12_DEMO_WEB_URL']) {
    assert.ok(new RegExp(`^${name} =\\s*$`, 'm').test(config), `${name} must be empty in the repository`);
  }
  assert.ok(!existsSync(join(ios, 'K12Stack.xcodeproj')), 'the Xcode project is generated, not committed');
  for (const file of sourceSwift) {
    const text = readFileSync(file, 'utf8');
    assert.ok(!/supabase\.co\b/.test(text), `${file} names a server`);
  }
});

test('the session is kept in the Keychain and nowhere else', () => {
  for (const file of appSwift) {
    const text = code(readFileSync(file, 'utf8'));
    if (/UserDefaults/.test(text)) {
      assert.ok(file.endsWith('/Services/LocalSettings.swift'), `${file} writes settings outside LocalSettings`);
      assert.ok(!/accessToken|refreshToken|SessionTokens/.test(text), 'a session must never be in UserDefaults');
    }
  }
  const keychain = read('ios/K12Stack/Services/KeychainStore.swift');
  assert.ok(/kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly/.test(keychain), 'the session must stay on this device');
});

test('the cloud builds start by hand and carry no secret', () => {
  const codemagic = read('codemagic.yaml');
  const workflows = codemagic.split(/\n  (?=[a-z][a-z-]*:\n)/).slice(1);
  assert.ok(workflows.length >= 2);
  for (const flow of workflows) assert.ok(/triggering:\s*\n\s*events: \[\]/.test(flow), 'a Codemagic workflow would start by itself');
  const actions = read('.github/workflows/ios.yml');
  assert.ok(!/secrets\./.test(actions), 'the iOS check must need no secret');
  assert.ok(/CODE_SIGNING_ALLOWED=NO/.test(actions), 'the iOS check must not sign');
});

test('the encryption answer in Info.plist still matches the code', () => {
  // The owner answered Apple's question "None of the algorithms mentioned above", so Info.plist says false.
  // That holds while the app uses only the system's HTTPS, the Keychain and a SHA-256 hash for sign-in.
  const plist = read('ios/Config/Info.plist');
  assert.ok(/<key>ITSAppUsesNonExemptEncryption<\/key>\s*<false\/>/.test(plist), 'Info.plist must carry the encryption answer');
  for (const file of sourceSwift) {
    const text = code(readFileSync(file, 'utf8'));
    assert.ok(!/import CommonCrypto|\bAES\b|ChaChaPoly|SecKeyCreateEncryptedData|SecKeyEncrypt|\bCCCrypt\b/.test(text),
      `${file} adds its own encryption: ask the owner to answer Apple's encryption question again before shipping`);
    if (/import CryptoKit/.test(text)) {
      const uses = text.match(/\b(SHA256|SHA384|SHA512|Insecure|AES|ChaChaPoly|HMAC|P256|P384|P521|Curve25519|HKDF)\b/g) || [];
      for (const u of uses) assert.ok(/^SHA(256|384|512)$/.test(u), `${file} uses CryptoKit ${u}: the encryption answer needs a fresh look`);
    }
  }
});

test('mileage tracking is the person\'s choice and the route never leaves the phone', () => {
  // Location is read in one place, and that place never talks to the server.
  for (const file of appSwift) {
    const text = code(readFileSync(file, 'utf8'));
    if (/CLLocationManager\b/.test(text)) {
      assert.ok(file.endsWith('/Services/MileageTracker.swift'), `${file} reads the phone's location outside MileageTracker`);
      assert.ok(!/backend|Backend|ServerCall|\.call\(/.test(text), 'MileageTracker must not talk to the server');
    }
  }
  // What is sent for a day: its date, its miles and a description. Nothing that says where.
  const core = read('ios/Packages/K12StackCore/Sources/K12StackCore/Mileage.swift');
  const args = core.match(/static func args\(for day[\s\S]*?\n    \}/);
  assert.ok(args, 'MileageReview.args is missing');
  const keys = [...args[0].matchAll(/"(p_[a-z_]+)"/g)].map((m) => m[1]);
  assert.deepEqual(keys, ['p_on', 'p_miles', 'p_description']);
  assert.ok(!/lat|lon|place|from|to:/.test(args[0].replace(/claimed\(countsCommute/g, '')), 'a day must not carry where the driving was');
  // Places and trips are PII: nothing in the mileage code hands them to an outside service (no map tiles,
  // no geocoding, no network of its own). The only thing sent is the approved day above, to the district's server.
  for (const file of ['ios/K12Stack/Services/MileageTracker.swift', 'ios/K12Stack/Services/MileageStore.swift',
    'ios/K12Stack/Views/MileageView.swift', 'ios/Packages/K12StackCore/Sources/K12StackCore/Mileage.swift']) {
    const text = code(read(file));
    assert.ok(!/import MapKit|\bMap\(|CLGeocoder|MKLocalSearch|MKDirections|URLSession|URLRequest|openURL|maps\.apple/.test(text),
      `${file} must not send a place or a trip to an outside service`);
  }
  // Off until the person turns it on.
  const store = read('ios/K12Stack/Services/MileageStore.swift');
  assert.ok(/var enabled = false/.test(store), 'mileage tracking must start off');
  assert.ok(/completeFileProtectionUntilFirstUserAuthentication/.test(store) && /isExcludedFromBackup = true/.test(store),
    'trips are protected by the passcode and left out of backups');
  // The phone says why it asks, and may track in the background only for this.
  const plist = read('ios/Config/Info.plist');
  for (const key of ['NSLocationWhenInUseUsageDescription', 'NSLocationAlwaysAndWhenInUseUsageDescription']) {
    assert.ok(plist.includes(`<key>${key}</key>`), `Info.plist must say why it asks (${key})`);
  }
  assert.ok(/<key>UIBackgroundModes<\/key>\s*<array>\s*<string>location<\/string>/.test(plist), 'background location is declared');
});
