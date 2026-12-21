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
  // A supervisor deciding a staff member's monthly mileage report (0232)
  'decide_expense_report',
  // Location shared with the person's own supervisors, by their choice, in work hours, and the staff map (0232)
  'my_location_sharing', 'share_location_with_supervisors', 'share_my_location', 'clear_my_location', 'staff_map',
  // Help on a work order (0229): which ChatGPT or Claude key answers, the district's or the person's own (0201).
  // The key goes to the server once and never comes back: these return only its last four characters.
  'ai_district_key_status', 'ai_district_key_save', 'ai_district_key_remove',
  'ai_my_key_status', 'ai_my_key_save', 'ai_my_key_remove',
  // Campuses and their street addresses (0233): the list, and a Facilities manager's change to an address
  'my_campuses', 'set_campus_address',
  // The scanner (0234): equipment by its tag or plate serial; a new work order from a scan, sent as the person (0004)
  'asset_by_code', 'create_work_order',
  // Photos on a work order (0235): where to store one, recording it, and the list. The photo goes to the private
  // work-order-photos bucket as the person, where the bucket's own policy checks who may add or read it.
  'work_order_photo_path', 'add_work_order_photo', 'work_order_photos',
  // "Your technician is on site" (0236): the technician's own switch; arriving sends only the work order's number
  'arrival_notices', 'set_arrival_notices', 'work_order_arrived',
  // Construction pay applications (0010, 0249): certifying, approving or returning one on the decision card, and
  // asking whoever owns a step. Each checks again who may; the ask stays inside K12 Stack.
  'certify_pay_app', 'approve_pay_app', 'return_pay_app', 'nudge_step',
  // Documents sent from the phone (0125, 0250): where one goes in the private district-documents bucket; a pay
  // application with its file; an invoice matched to its order (Accounts Payable enters it, from its own inbox
  // when someone else sent it); and a quote's vendor before the requisition opens with the quote on it.
  'document_upload_path', 'pay_app_form', 'submit_pay_app_upload', 'invoice_upload_form', 'upload_invoice',
  'enter_inbox_invoice', 'return_inbox_invoice', 'quote_upload_form',
  // Releasing a payment run with Face ID (0251): the person's phones, adding or removing one, and a two-minute
  // challenge. The release itself goes through the payment-release service, which checks the signature first.
  'release_key_status', 'register_release_key', 'remove_release_key', 'release_challenge',
  // Transportation (0244, 0245): a driver's bus and checklist today, recording an inspection, and approving or
  // denying a trip on the decision card. Each checks again who may.
  'tr_my_bus', 'tr_submit_inspection', 'tr_decide_trip',
  'tr_trip', 'tr_assign_trip', 'tr_incident', 'tr_file_referral', 'tr_close_incident',
  // Elevate appraisal steps (0191): an appraisal, a visit and my own, then Elevate's functions for goals, conferences,
  // feedback, ratings, the summative, an answer, a second appraisal and acknowledging. Each checks again who may.
  'elevate_my', 'elevate_evaluation', 'elevate_observation', 'elevate_goal_save', 'elevate_conference_save', 'elevate_observation_save', 'elevate_observation_share', 'elevate_rate', 'elevate_summative_share', 'elevate_respond', 'elevate_second_request', 'elevate_acknowledge',
  // IT tickets (0253, 0025): my tickets and one ticket's card, then the Technology Stack's own functions for status,
  // note, priority and assignment, the timer, logged minutes and supplies. Each checks again who may.
  'my_it_tickets', 'it_ticket_card', 'update_it_ticket', 'start_it_timer', 'stop_it_timer', 'log_it_time', 'use_it_supply',
  // Business and Finance on the phone (0254)
  'requisition_coding_card', 'code_requisition', 'invoice_exception_card', 'resolve_invoice', 'decide_budget_transfer', 'post_journal_entry', 'create_payment_run',
  // Planning, federal programs and governance on the phone (0255): deciding a plan, finishing an action step, writing
  // an objective's review, reviewing and filing federal documentation, and closing a Board directive or priority.
  // Each is the stack's own function, which checks again who may.
  'pf_decide_plan', 'pf_complete_action', 'planning_review_form', 'pf_save_review', 'fp_review', 'federal_requirement_card', 'fp_attach_upload', 'fp_attach_evidence', 'fp_submit', 'save_directive', 'save_priority',
  // The phone's own list of the website screens it has natively (0272), and Payroll's screens, to read only: Payroll's
  // steps are taken on the website.
  'my_app_areas', 'payroll_app', 'payroll_run_app', 'payroll_setup_app', 'payroll_person_app',
  // A department's money approval with Face ID (0273): the challenge the phone signs; the service checks it.
  'approval_challenge',
  // Cleanliness inspections (0270), the Work Order Stack's own functions.
  'cleanliness_scorecard', 'cleanliness_walks', 'record_cleanliness_inspection',
  // Safety and Security (0261, 0262, 0275), the stack's own functions.
  'ss_today', 'ss_door_walk', 'ss_record_inspection', 'ss_deficiencies', 'ss_mark_fixed', 'ss_recheck_deficiency', 'ss_report_options', 'ss_report_deficiency',
  // The screens every stack shares (0278): Settings and Bulk import, with the website's own set_setting and import_rows.
  'my_stack_settings', 'set_setting', 'my_import_kinds', 'import_rows',
  // Signatures (0204): the person's envelopes, and signing with the link's own token, as a signer's page does.
  'signature_envelopes', 'signature_envelope', 'signature_remind', 'signature_void', 'signature_sign_link',
  'public_signature_open', 'public_signature_send_code', 'public_signature_prove', 'public_signature_consent',
  'public_signature_submit', 'public_signature_decline',
  // The Safety and Security setup (0261, 0278).
  'ss_campuses', 'ss_save_campus_profile', 'ss_counsel', 'ss_grants', 'ss_grant', 'ss_revoke_grant', 'ss_grant_people',
  // Game tickets as Wallet passes (0280): events, tickets at no charge, and scanning at the gate.
  'ticket_events_list', 'ticket_event', 'ticket_event_save', 'ticket_issue', 'ticket_void', 'ticket_scan',
  // CarPlay (0279, 0246): a run's stops with counts for its driver and aide today; names only while the bus is stopped.
  'tr_my_run_stops', 'tr_run_riders',
  // A second sign-in step (0288): the person's own status, recording a code that checked out, turning it off before the
  // last app goes, the district's rule to read, and resets two administrators approve. The authenticator apps
  // themselves are added and removed through the sign-in service's own MFA API, as the person.
  'mfa_status', 'mfa_verified', 'mfa_turn_off', 'mfa_rules', 'mfa_resets_list', 'mfa_reset_request', 'mfa_reset_decide',
  // District backups (0289): status and history to read; Run now goes through the district-backup service. Keys, where
  // copies go, approvals and downloads stay on the website.
  'backup_overview',
];

// The district's own services the phone may reach, as the signed-in person. Each asks the database first.
const MAY_REACH = ['wo-help', 'payment-release', 'signatures', 'wallet-pass', 'district-backup'];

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

test('the phone reaches only the district services it may, and each one exists', () => {
  const help = read('ios/Packages/K12StackCore/Sources/K12StackCore/Help.swift');
  const body = help.match(/enum EdgeFunction[^{]*\{([\s\S]*?)\n\}/);
  assert.ok(body, 'EdgeFunction is missing');
  const names = [...body[1].matchAll(/case\s+\w+\s*=\s*"([^"]+)"/g)].map((m) => m[1]);
  assert.deepEqual(names, MAY_REACH);
  for (const name of names) {
    assert.ok(existsSync(join(root, 'supabase', 'functions', name, 'index.ts')), `${name} is not a service in this repository`);
  }
  for (const file of sourceSwift) {
    const text = readFileSync(file, 'utf8');
    const reached = [...text.matchAll(/functions\/v1\/([a-z-]+)/g)].map((m) => m[1]);
    assert.deepEqual(reached, [], `${file} names a service directly instead of through EdgeFunction`);
  }
});

test('Spanish is offered, and the microphone, speech and camera say why they are asked for', () => {
  const plist = read('ios/Config/Info.plist');
  assert.ok(/<key>CFBundleLocalizations<\/key>\s*<array>\s*<string>en<\/string>\s*<string>es<\/string>/.test(plist), 'Info.plist must list English and Spanish');
  for (const key of ['NSMicrophoneUsageDescription', 'NSSpeechRecognitionUsageDescription', 'NSCameraUsageDescription']) {
    assert.ok(new RegExp(`<key>${key}</key>\\s*<string>[^<]{20,}</string>`).test(plist), `${key} must say why`);
  }
  const strings = JSON.parse(read('ios/K12Stack/Resources/Localizable.xcstrings'));
  const translated = Object.values(strings.strings).filter((s) => s.localizations?.es?.stringUnit?.value).length;
  assert.ok(translated >= 150, 'the app\'s own words are in Spanish');
  // A Spanish note is kept with its English, so every reader of the work order can follow it.
  assert.ok(/NoteText\.forWorkOrder\(english:/.test(read('ios/K12Stack/Views/NoteComposer.swift')));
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

test('every on-device use asks the district first, and a read-out names no work item', () => {
  const ai = read('ios/K12Stack/Services/AppleIntelligence.swift');
  const ask = ai.match(/private static func ask\([\s\S]*?\n    \}/);
  assert.ok(ask && /districtRefusal\(use\)/.test(ask[0]), 'the shared ask checks the district for its use');
  for (const use of ['help', 'tidyNote', 'translate', 'summarize'])
    assert.ok(new RegExp(`ask\\(\\.${use}\\b`).test(ai), `${use} goes through the shared ask`);
  const answers = ai.match(/static func answers\([\s\S]*?\n    \}/);
  assert.ok(answers && /districtRefusal\(\.ask\)/.test(answers[0]), 'looking up answers checks the district first');
  assert.ok(!/LanguageModelSession\(/.test(ai.replace(ask[0], '').replace(/static func (destination|troubleshootingIdeas|answers)[\s\S]*?\n    \}/g, '')),
    'no other place starts the phone model without the check');
  const core = read('ios/Packages/K12StackCore/Sources/K12StackCore/PhoneAI.swift');
  const spoken = core.match(/static func waitingSpoken[\s\S]*?\n    \}/);
  assert.ok(spoken && !/\.title|\.detail/.test(spoken[0]), 'what is read aloud for the waiting list carries counts and areas, not titles');
  assert.ok(/let spoken = PhoneSummary\.waitingSpoken/.test(ai), 'the waiting list read-out always speaks the counts');
});

test('Apple Intelligence only looks answers up, as the person, by a key they were offered', () => {
  const ai = read('ios/K12Stack/Services/AppleIntelligence.swift');
  const tool = ai.match(/struct LookUpAnswer: Tool \{[\s\S]*?\n\}/);
  assert.ok(tool, 'the lookup tool is missing');
  assert.ok(/PhoneAsk\.key\(arguments\.key, among: offers\)/.test(tool[0]), 'an unknown key is not looked up');
  assert.ok(/assistant\.open\(\.answer,/.test(tool[0]) && !/\.process|send\(|submit/.test(tool[0]), 'the tool only reads answers');
  assert.ok(/PhoneAsk\.toolText\(turn\)/.test(tool[0]), 'the model reads back only the screen\'s words');
  const core = read('ios/Packages/K12StackCore/Sources/K12StackCore/PhoneAsk.swift');
  assert.ok(/reply\.isPrivate[\s\S]{0,80}reply\.quiet/.test(core), 'a private answer gives the model no amounts');
});

test('records open in the app from Siri and Spotlight, as the person, with no requester\'s words', () => {
  const ent = read('ios/K12Stack/Intents/RecordEntities.swift');
  for (const name of ['OpenWorkOrderIntent', 'OpenITTicketIntent', 'OpenCampusIntent']) {
    const body = ent.split(new RegExp(`struct ${name}: OpenIntent \\{`))[1].split(/\n\}\n/)[0];
    assert.ok(/authenticationPolicy[^\n]*\.requiresAuthentication/.test(body), `${name} can run on a locked phone`);
    assert.ok(/OpenURLIntent\(AppLink\./.test(body), `${name} opens only the app's own link`);
  }
  assert.ok(/SpotlightEntry\.entries\(orders:/.test(ent) && /SpotlightEntry\.entries\(tickets:/.test(ent) && /SpotlightEntry\.entries\(campuses:/.test(ent),
    'entities are made from the Spotlight entries, which carry no titles or names');
  assert.ok(!/\.title\b(?!:)/.test(ent.replace(/entry\.title/g, '')), 'no record title goes into an entity');
});

test('a campus opens Apple Maps from its own record, and only a manager changes it', () => {
  const dir = read('ios/K12Stack/Services/Directions.swift');
  assert.ok(/campus\.mapsURL/.test(dir) && /openInMaps/.test(dir), 'directions go to Apple Maps');
  const core = read('ios/Packages/K12StackCore/Sources/K12StackCore/WorkOrders.swift');
  assert.ok(/https:\/\/maps\.apple\.com\//.test(core), 'the address link is Apple Maps');
  const sql = read('supabase/migrations/0233_campus_addresses.sql');
  assert.ok(/_campus_address_editor\(me, r\.owner_stack\)/.test(sql) && /write_audit\('facilities\.campus\.address'/.test(sql),
    'the server decides who may change an address, and records it');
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

test('Siri knows at most ten shortcuts, each with the app name, and a work order asks which kind first', () => {
  // Apple allows an app ten App Shortcuts; an eleventh fails the build (Core 0228, docs/design/voice.md).
  const text = read('ios/K12Stack/Intents/Intents.swift');
  const provider = text.slice(text.indexOf('struct K12StackShortcuts'));
  const shortcuts = provider.split('AppShortcut(').slice(1);
  assert.ok(shortcuts.length >= 4 && shortcuts.length <= 10, `${shortcuts.length} App Shortcuts: Apple allows ten`);
  for (const one of shortcuts) {
    const phrases = [...one.matchAll(/^\s*"(.*)",$/gm)].map((m) => m[1]);
    assert.ok(phrases.length > 0, 'a shortcut has no phrases');
    for (const phrase of phrases) {
      assert.ok(phrase.includes('\\(.applicationName)'), `"${phrase}" does not name the app`);
      assert.ok((phrase.match(/\\\(\\\./g) || []).length <= 1, `"${phrase}" holds more than one parameter`);
    }
  }
  const ask = read('ios/K12Stack/Intents/AskAbout.swift');
  const submit = ask.slice(ask.indexOf('struct SubmitWorkOrderIntent'));
  assert.ok(submit.indexOf('var kind') < submit.indexOf('var problem'), 'the kind of work order is asked before the problem');
  assert.ok(/maintenance or a technology work order/.test(submit), 'Siri asks whether it is maintenance or technology');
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
      // A P-256 signing key that proves who is releasing a payment is authentication, which Apple's export
      // question leaves out of "encryption"; key agreement or anything that hides data would not be.
      const signingOnly = (u) => u === 'P256' && !/P256\.KeyAgreement|SharedSecret/.test(text)
        && /SecureEnclave\.P256\.Signing/.test(text);
      for (const u of uses) assert.ok(/^SHA(256|384|512)$/.test(u) || signingOnly(u), `${file} uses CryptoKit ${u}: the encryption answer needs a fresh look`);
    }
  }
});

test('mileage tracking is the person\'s choice and the route never leaves the phone', () => {
  // Location is read in one place, and that place never talks to the server.
  for (const file of appSwift) {
    const text = code(readFileSync(file, 'utf8'));
    if (/CLLocationManager\b/.test(text)) {
      // ArrivalWatcher asks for permission and watches campus circles; it never reads where the phone is.
      if (file.endsWith('/Services/ArrivalWatcher.swift')) {
        assert.ok(!/\.location\b|startUpdatingLocation|requestLocation|CLLocationUpdate/.test(text), 'ArrivalWatcher must not read where the phone is');
        continue;
      }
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
  assert.ok(/<key>UIBackgroundModes<\/key>\s*<array>(\s*<string>\w+<\/string>)*\s*<string>location<\/string>/.test(plist), 'background location is declared');
});

test('sharing location with supervisors is the person\'s choice, never from home, and only through one call', () => {
  // Thomas, Dec 15: supervisors see their staff on a map, for those who turned location on (Core 0232).
  const store = read('ios/K12Stack/Services/MileageStore.swift');
  assert.ok(/var sharing = false/.test(store), 'sharing must start off');
  // A position leaves the phone in one place, AppModel, and only through LocationSharePolicy, which never sends one
  // from inside the person's home.
  for (const file of appSwift) {
    const text = code(readFileSync(file, 'utf8'));
    if (/\.share_my_location\b/.test(text)) {
      assert.ok(file.endsWith('/App/AppModel.swift'), `${file} sends a position outside AppModel`);
      assert.ok(/LocationSharePolicy\.step\(/.test(text) && /LocationSharePolicy\.args\(/.test(text),
        'a position is sent only as LocationSharePolicy decides');
    }
  }
  const policy = code(read('ios/Packages/K12StackCore/Sources/K12StackCore/LocationShare.swift'));
  assert.ok(/home\.contains\(point\)/.test(policy) && /return last\?\.cleared == true \? \.skip : \.clear/.test(policy),
    'at home the phone takes the position back and sends nothing');
  const args = policy.match(/static func args\(_ step[\s\S]*?\n    \}/);
  assert.ok(args, 'LocationSharePolicy.args is missing');
  assert.deepEqual([...args[0].matchAll(/"(p_[a-z_]+)"/g)].map((m) => m[1]), ['p_lat', 'p_lon', 'p_accuracy']);
  // Turned on only from the person's own switch, after a confirmation that says who will see it.
  const sharingView = code(read('ios/K12Stack/Views/LocationSharingView.swift'));
  assert.ok(/confirmationDialog/.test(sharingView) && /whoSees/.test(sharingView), 'turning sharing on is confirmed, with who sees it');
  const model = code(read('ios/K12Stack/App/AppModel.swift'));
  assert.equal((model.match(/mileage\.setSharing\(true\)/g) || []).length, 0, 'nothing turns sharing on but the person\'s switch');
  assert.ok(/stopSharingBeforeLeaving\(\)\s*\n\s*mileage\.deleteEverything\(\)/.test(model), 'signing out stops sharing first');
  // Always in view while it is on.
  assert.ok(/mileage\.sharing/.test(code(read('ios/K12Stack/Views/HomeView.swift'))), 'the home screen shows when location is shared');
  // The map: drawn by Apple Maps on the phone, with no geocoding, search or network of its own.
  for (const file of ['ios/K12Stack/Views/StaffMapView.swift', 'ios/K12Stack/Views/LocationSharingView.swift',
    'ios/Packages/K12StackCore/Sources/K12StackCore/LocationShare.swift']) {
    assert.ok(!/CLGeocoder|MKLocalSearch|MKDirections|URLSession|URLRequest|openURL|maps\.apple/.test(code(read(file))),
      `${file} must not hand a position to an outside service`);
  }
});

test('every screen shares the glass look, and it turns solid when transparency is turned down', () => {
  const glass = code(read('ios/K12Stack/Views/Glass.swift'));
  for (const setting of ['accessibilityReduceTransparency', 'colorSchemeContrast']) {
    assert.ok(glass.includes(setting), `Glass.swift must follow ${setting}`);
  }
  for (const file of sourceSwift.filter((f) => f.includes('/Views/'))) {
    const text = code(readFileSync(file, 'utf8'));
    if (/\b(List|Form) \{/.test(text)) assert.ok(text.includes('.glassList()'), `${file} has a list without the shared look`);
    assert.ok(!/secondarySystemBackground/.test(text) || file.endsWith('Glass.swift'), `${file} draws its own card: use .pane()`);
  }
});

test('the brand opening never holds anything up and follows Reduce Motion', () => {
  const view = code(read('ios/K12Stack/Views/OpeningView.swift'));
  assert.ok(view.includes('.allowsHitTesting(false)'), 'a tap goes straight through the opening');
  assert.ok(view.includes('.accessibilityHidden(true)'), 'VoiceOver never sees the opening');
  assert.ok(/isReduceMotionEnabled/.test(view), 'Reduce Motion gets the still version');
  assert.ok(!/Image\(|URLSession|Bundle\.main\.url|\.mp4\b|\.mov\b|Lottie|SceneKit/.test(view), 'the opening is drawn in code, with nothing to load or license');
  const root = code(read('ios/K12Stack/App/K12StackApp.swift'));
  assert.ok(/onOpenURL[\s\S]*OpeningGate\.cameForSomething = true/.test(root), 'a link skips the opening');
  assert.ok(/onChange\(of: model\.path\)[\s\S]*endOpening\(\)/.test(root), 'a shortcut or Siri moving to a screen ends the opening');
  assert.ok(/phase == \.background[\s\S]*OpeningGate\.cameForSomething = false[\s\S]*styleOnReturn\(away:/.test(root), 'the opening plays again when the person comes back');
  assert.ok(/private func endOpening\(\) \{\s*OpeningGate\.cameForSomething = true/.test(root), 'coming back for something skips it');
  const tracker = code(read('ios/K12Stack/Services/MileageTracker.swift'));
  assert.ok(/didReceive[\s\S]*OpeningGate\.cameForSomething = true/.test(tracker), 'a notification skips the opening');
  const plan = read('ios/Packages/K12StackCore/Sources/K12StackCore/Opening.swift');
  const pace = Number(/static let pace: Double = ([\d.]+)/.exec(plan)?.[1]);
  const beats = [...plan.matchAll(/case \.animated: ([\d.]+) \* pace/g)].map((m) => Number(m[1]));
  const length = beats.reduce((a, b) => a + b, 0) * pace;
  assert.equal(beats.length, 2, 'the fade start and the fade length');
  assert.ok(length > 0 && length <= 3, `the opening lasts three seconds at most (${length})`);
  const wait = Number(/static let longestWait: TimeInterval = ([\d.]+)/.exec(plan)?.[1]);
  assert.ok(wait > 0 && wait <= 2, 'it waits for the app two seconds at most');
  const quick = Number(/static let quickSwitch: TimeInterval = ([\d.]+)/.exec(plan)?.[1]);
  assert.ok(quick > 0, 'a quick switch away and back skips it');
});

test('the widget and the Lock Screen show counts and a work order number, never what it is about', () => {
  const glance = code(read('ios/Packages/K12StackCore/Sources/K12StackCore/Glance.swift'));
  const fields = [...glance.matchAll(/^\s+public var (\w+): /gm)].map((m) => m[1]);
  for (const field of fields.slice(0, 5)) assert.ok(['waiting', 'openWorkOrders', 'dueSoon', 'hasWorkOrders', 'updated'].includes(field), `the widget file holds ${field}`);
  const shared = code(read('ios/K12Stack/Shared/JobActivity.swift'));
  assert.ok(!/title|requester|note|detail/i.test(shared.replace(/\/\/.*$/gm, '')), 'the Lock Screen job carries no title, name or note');
  for (const file of swift.filter((f) => f.includes('/K12StackWidgets/'))) {
    const text = readFileSync(file, 'utf8');
    assert.ok(!/URLSession|Backend|Keychain|supabase/i.test(text), `${file} must not reach the server or the sign-in`);
  }
  // The signed TestFlight build stays on project.yml until the widget's identifiers are registered.
  assert.ok(/xcodegen generate\s*$/m.test(read('codemagic.yaml')) || /cd ios && xcodegen generate\n/.test(read('codemagic.yaml')), 'the signed build is unchanged');
  assert.ok(/--spec project-widgets\.yml/.test(read('.github/workflows/ios.yml')), 'the unsigned build compiles the widget');
  // The app's own links only move between screens: nothing in them approves, sends or signs in.
  const model = code(read('ios/K12Stack/App/AppModel.swift'));
  const follow = /private func follow\(_ link: AppLink\) \{([\s\S]*?)\n    \}/.exec(model)?.[1] ?? '';
  assert.ok(follow && !/await|backend|act\(/.test(follow), 'a link only changes the screen');
});

test('the scanner sends only a tag or a serial, and matches invoices on the phone', () => {
  const view = code(read('ios/K12Stack/Views/ScanView.swift'));
  assert.ok(/model\.asset\(code:/.test(view) && /invoice\.match\(in: model\.work\)/.test(view));
  assert.ok(!/backend|URLSession/.test(view), 'the scanner talks to the server only through the app model');
  assert.ok(/clientRef = UUID\(\)\.uuidString/.test(view), 'one reference per new work order form, so sending twice opens one');
});

test('approving from a notification needs the phone unlocked and a clean pass, and says nothing private', () => {
  const notifier = code(read('ios/K12Stack/Services/ApprovalNotifier.swift'));
  assert.ok(/approveAction[\s\S]*options: \[\.authenticationRequired\]/.test(notifier), 'Approve asks for Face ID, Touch ID or the passcode');
  assert.ok(/ApprovalAlerts\.outcome\(item: item, review: review\)/.test(notifier), 'the item and its checks are read fresh before approving');
  assert.ok(!/decline_|deny_|decide_requisition/.test(notifier), 'a notification never declines, denies or sends back');
  const alerts = code(read('ios/Packages/K12StackCore/Sources/K12StackCore/ApprovalAlerts.swift'));
  assert.ok(!/item\.(title|detail)/.test(alerts), 'the notification never shows a to-do\'s own words');
  const plist = read('ios/Config/Info.plist');
  assert.ok(/BGTaskSchedulerPermittedIdentifiers[\s\S]*org\.k12stack\.app\.refresh/.test(plist));
});

test('offline, only work order changes wait, kept locked on the phone and gone at sign-out', () => {
  const outbox = code(read('ios/Packages/K12StackCore/Sources/K12StackCore/Offline.swift'));
  const mayWait = /public static func mayWait[\s\S]*?\n    \}/.exec(outbox)?.[0] ?? '';
  assert.ok(/case \.update_work_order/.test(mayWait) && /case \.create_work_order/.test(mayWait) && /default:\s*return false/.test(mayWait),
    'only work order changes may wait for a signal');
  assert.ok(!/approve|deny|decide|invoice|requisition|absence|issue_part|mileage|expense/.test(mayWait), 'money and approvals never wait');
  assert.ok(/p_client_ref/.test(mayWait), 'a new work order waits only with its own reference, so it is never made twice');
  const store = code(read('ios/K12Stack/Services/OfflineStore.swift'));
  assert.ok(/\.completeFileProtection/.test(store) && /isExcludedFromBackup = true/.test(store), 'kept locked and out of backups');
  assert.ok(!/UserDefaults|URLSession/.test(store));
  const model = code(read('ios/K12Stack/App/AppModel.swift'));
  for (const name of ['func signOut', 'func forgetServer']) {
    const body = new RegExp(`${name}\\(\\) async \\{([\\s\\S]*?)\\n    \\}`).exec(model)?.[1] ?? '';
    assert.ok(/OfflineStore\.forgetAll\(\)/.test(body), `${name} leaves nothing offline behind`);
  }
});

test('Spotlight finds work orders by number and campuses by name, and nothing anyone wrote', () => {
  const entries = code(read('ios/Packages/K12StackCore/Sources/K12StackCore/Spotlight.swift'));
  assert.ok(!/order\.(title|detail|note|assignee|assignedTo|room|assetName)\b/.test(entries),
    'a work order\'s own words and people\'s names stay out of Spotlight');
  const index = code(read('ios/K12Stack/Services/SpotlightIndex.swift'));
  assert.ok(/protectionClass: \.complete/.test(index), 'the index is readable only while the phone is unlocked');
  const model = code(read('ios/K12Stack/App/AppModel.swift'));
  for (const name of ['func signOut', 'func forgetServer']) {
    const body = new RegExp(`${name}\\(\\) async \\{([\\s\\S]*?)\\n    \\}`).exec(model)?.[1] ?? '';
    assert.ok(/SpotlightIndex\.clear\(\)/.test(body), `${name} empties Spotlight`);
  }
});

test('a shared photo is redrawn on the phone and the Share sheet sends nothing itself', () => {
  const shared = code(read('ios/K12Stack/Shared/SharedPhoto.swift'));
  assert.ok(/CGImageSourceCreateThumbnailAtIndex/.test(shared), 'the photo is redrawn smaller, so its place and camera stay behind');
  assert.ok(/\.completeFileProtection/.test(shared), 'the waiting photo is readable only while the phone is unlocked');
  const share = files(join(ios, 'K12StackShare'), '.swift').map((f) => code(readFileSync(f, 'utf8'))).join('\n');
  assert.ok(share.length > 0, 'the Share extension is missing');
  assert.ok(!/Backend|ServerCall|URLSession|Keychain|SessionTokens/.test(share), 'the Share extension holds no sign-in and sends nothing');
  const model = code(read('ios/K12Stack/App/AppModel.swift'));
  assert.ok(/func pickUpSharedPhoto\(\)[\s\S]*?guard phase == \.ready/.test(model), 'a shared photo waits until the person is signed in');
  const body = /func signOut\(\) async \{([\s\S]*?)\n    \}/.exec(model)?.[1] ?? '';
  assert.ok(/SharedPhoto\.forget\(\)/.test(body), 'signing out drops a waiting photo');
  const server = code(read('ios/Packages/K12StackCore/Sources/K12StackCore/Server.swift'));
  assert.ok(/photoBucket = "work-order-photos"/.test(server), 'photos go only to the private work order bucket');
  assert.ok(/guard Self\.isPhotoPath\(path\)/.test(server), 'only a path the server handed out is stored or read');
});

test('an arrival sends only the work order number, starts off, and stops on sign-out', () => {
  const arrival = code(read('ios/Packages/K12StackCore/Sources/K12StackCore/Arrival.swift'));
  assert.ok(/static func args\([^)]*\)[^{]*\{\s*\.object\(\["p_id":[^\]]*\]\)/.test(arrival), 'an arrival carries the work order number and nothing else');
  const watcher = code(read('ios/K12Stack/Services/ArrivalWatcher.swift'));
  const calls = [...watcher.matchAll(/\.call\(\.(\w+)/g)].map((m) => m[1]);
  assert.deepEqual([...new Set(calls)], ['work_order_arrived'], 'the watcher sends only the arrival');
  assert.ok(/\.call\(\.work_order_arrived, ArrivalPlan\.args\(id\)\)/.test(watcher), 'no place leaves the phone');
  const model = code(read('ios/K12Stack/App/AppModel.swift'));
  assert.ok(/var arrivalNoticesOn = false/.test(model), 'arrival notices start off');
  const body = /func signOut\(\) async \{([\s\S]*?)\n    \}/.exec(model)?.[1] ?? '';
  assert.ok(/ArrivalWatcher\.shared\.stop\(\)/.test(body), 'signing out stops watching for arrivals');
  const settings = code(read('ios/K12Stack/Views/SettingsView.swift'));
  assert.ok(/confirmationDialog\([\s\S]*?ArrivalPlan\.disclosure/.test(settings), 'the person reads what is sent before turning it on');
});

test('the Apple Watch holds no sign-in, reaches no server, and approves only on a clean pass the person turned on', () => {
  const watch = files(join(ios, 'K12StackWatch'), '.swift').map((f) => code(readFileSync(f, 'utf8'))).join('\n');
  assert.ok(watch.length > 0, 'the Watch app is missing');
  assert.ok(!/Backend|ServerCall|URLSession|URLRequest|Keychain|SessionTokens|UserDefaults|FileManager/.test(watch),
    'the watch holds no sign-in, saves nothing and talks only to the iPhone');
  const link = code(read('ios/K12Stack/Services/WatchLink.swift'));
  assert.ok(/guard LocalSettings\.watchApprovals else \{ return \.approvalsOff \}/.test(link), 'watch approvals are off until the person turns them on');
  assert.ok(/ApprovalNotifier\.approveChecked\(itemID: item\)/.test(link), 'a watch approval goes through the same fresh clean-pass check as a notification');
  assert.ok(/WatchDesk\.change\(for: ask\)/.test(link), 'only a well-formed start or close is sent');
  const settings = read('ios/K12Stack/Services/LocalSettings.swift');
  assert.ok(/var watchApprovals: Bool \{\s*get \{ store\.bool\(/.test(settings), 'watch approvals start off');
  const model = code(read('ios/K12Stack/App/AppModel.swift'));
  const body = /func signOut\(\) async \{([\s\S]*?)\n    \}/.exec(model)?.[1] ?? '';
  assert.ok(/LocalSettings\.watchApprovals = false/.test(body), 'signing out turns watch approvals off');
});

test('a guided answer shows who is on first, and a nudge is confirmed and stays inside K12 Stack', () => {
  const steps = code(read('ios/K12Stack/Views/GuidedSteps.swift'));
  assert.ok(!/Backend|ServerCall|URLSession/.test(steps), 'the steps view reaches the server only through the model');
  assert.ok(/confirmationDialog/.test(steps) && /Button\("Nudge"\) \{ Task \{ await nudge\(step\) \} \}/.test(steps),
    'a nudge is sent only after the person confirms it');
  assert.ok(/NavigationLink\(value: Route\.decide\(item\)\)/.test(steps), 'the person\'s own step opens the decision card');
  const replies = code(read('ios/Packages/K12StackCore/Sources/K12StackCore/Replies.swift'));
  assert.ok(/No email is sent\./.test(replies), 'the confirmation says no email is sent');
  assert.ok(/\.object\(\["p_source": \.string\(nudge\.source\), "p_ref": \.string\(nudge\.ref\)\]\)/.test(replies),
    'a nudge carries only which step, never any words');
  const model = code(read('ios/K12Stack/App/AppModel.swift'));
  assert.ok(/func nudge\(_ step: GuidedStep\)[\s\S]*?backend\.call\(\.nudge_step, args\)/.test(model), 'one call asks the owner');
  const migration = read('supabase/migrations/0249_guided_pay_apps.sql');
  assert.ok(/'capital\.pay_app_nudge'[\s\S]*?'\{inapp\}'/.test(migration), 'the nudge topic sends no email by default');
});

test('a document goes only to the district bucket, and nothing is entered or sent until the person confirms it', () => {
  const server = code(read('ios/Packages/K12StackCore/Sources/K12StackCore/Server.swift'));
  assert.ok(/documentBucket = "district-documents"/.test(server), 'documents go only to the private district bucket');
  assert.ok(/guard Self\.isDocumentPath\(path\)/.test(server), 'only a path the server handed out is stored');
  const views = code(read('ios/K12Stack/Views/UploadViews.swift'));
  assert.ok(!/Backend|ServerCall|URLSession/.test(views), 'the upload screens reach the server only through the model');
  assert.equal((views.match(/confirmationDialog/g) ?? []).length, 2, 'a pay application and an invoice each ask before sending');
  const model = code(read('ios/K12Stack/App/AppModel.swift'));
  assert.ok(/func storeDocument[\s\S]*?backend\.call\(\.document_upload_path[\s\S]*?backend\.uploadDocument/.test(model),
    'the server names the place before the file is stored');
  // A requisition from a quote opens in the conversation, so the stack's checks show before the person sends it.
  assert.ok(/func startRequisition[\s\S]*?assistant\.open\(\.process, key: QuoteForm\.process/.test(model));
  const migration = read('supabase/migrations/0250_phone_uploads.sql');
  assert.ok(/'finance\.invoice_inbox'[\s\S]*?'\{inapp\}'/.test(migration), 'an invoice sent to Accounts Payable sends no email by default');
});

test('a payment run is released only with a Face ID signature from a key kept in the Secure Enclave', () => {
  const signer = code(read('ios/K12Stack/Services/ReleaseSigner.swift'));
  assert.ok(/SecureEnclave\.P256\.Signing\.PrivateKey/.test(signer), 'the key is made in the Secure Enclave');
  assert.ok(/\.biometryCurrentSet/.test(signer), 'a new Face ID enrollment makes the key unusable');
  assert.ok(/deviceOwnerAuthenticationWithBiometrics/.test(signer), 'Face ID only, with no passcode fallback');
  assert.ok(/kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly/.test(signer), 'the key stays on this phone');
  const swift = sourceSwift.map((f) => code(readFileSync(f, 'utf8'))).join('\n');
  assert.ok(!/release_payment_run/.test(swift), 'the phone never calls the release without the signature');
  const view = code(read('ios/K12Stack/Views/ReleaseView.swift'));
  assert.ok(!/Backend|ServerCall|URLSession/.test(view), 'the release screen reaches the server only through the model');
  const model = code(read('ios/K12Stack/App/AppModel.swift'));
  assert.ok(/func release\([\s\S]*?signer\.sign\([\s\S]*?backend\.call\(\.paymentRelease/.test(model), 'the signature comes before the call');
  const migration = read('supabase/migrations/0251_phone_release.sql');
  assert.ok(/'finance\.release_phone'/.test(migration), 'the person is told when a phone is added or removed');
  assert.ok(/revoke all on (table )?release_keys/i.test(migration) || /revoke[\s\S]*release_keys[\s\S]*authenticated/i.test(migration), 'keys are not readable as a table');
});

test('a second sign-in step is asked for on the phone, never skipped, and backups keep their keys on the website', () => {
  // check_sign_in (0288): a code or a set-up is a screen, not a sign-out; the district's own refusal still signs out.
  const model = code(read('ios/K12Stack/App/AppModel.swift'));
  const refresh = /func refresh\(\) async \{([\s\S]*?)\n    \}/.exec(model)?.[1] ?? '';
  assert.ok(/SignInCheck\(json: reply\)/.test(refresh), 'the sign-in check is read by SignInCheck');
  assert.ok(/case let \.refused\(why\):\s*await backend\.signOut\(\)/.test(refresh), 'a refusal by the district\'s sign-in rules signs out');
  assert.ok(/case \.verify, \.enroll:[\s\S]*?phase = \.secondStep[\s\S]*?return/.test(refresh), 'a code or a set-up stops before any staff screen opens');
  const core = code(read('ios/Packages/K12StackCore/Sources/K12StackCore/SignInSecurity.swift'));
  assert.ok(/case "verify": self = \.verify/.test(core) && /case "enroll": self = \.enroll/.test(core), 'verify and enroll are read from mfa');
  // A code that checks out hands back a stronger session, kept exactly as a sign-in's is: in the Keychain.
  const backend = code(read('ios/K12Stack/Services/Backend.swift'));
  const verify = /func mfaVerify\([\s\S]*?\n    \}/.exec(backend)?.[0] ?? '';
  assert.ok(/SessionTokens\(tokenReply:/.test(verify) && /keep\(fresh\)/.test(verify), 'the new session replaces the stored one');
  assert.ok(/backend\.mfaVerify\([\s\S]*?backend\.call\(\.mfa_verified/.test(model), 'the server hears of the code right after it checks out');
  // Only the person's own factor ids go into an address, and only six digits go to the sign-in service.
  const server = code(read('ios/Packages/K12StackCore/Sources/K12StackCore/Server.swift'));
  for (const fn of ['mfaChallenge', 'mfaVerify', 'mfaUnenroll']) {
    const body = new RegExp(`func ${fn}\\([\\s\\S]*?\\n    \\}`).exec(server)?.[0] ?? '';
    assert.ok(/guard SignInSecurity\.isFactorID\(factor\)/.test(body), `${fn} checks the factor id first`);
  }
  assert.ok(/let digits = SignInSecurity\.code\(code\)/.test(server), 'the code is six digits or nothing is sent');
  // The last app goes only after the server turns the step off, and a refusal that wants a fresh code is tried once more.
  assert.ok(/if isLast \{[\s\S]*?\.mfa_turn_off[\s\S]*?return reply\["reason"\][\s\S]*?\}\s*try await backend\.mfaUnenroll/.test(model),
    'removing the last app asks the server first and stops when it says no');
  const fresh = /func withFreshCode\([\s\S]*?\n    \}/.exec(model)?.[0] ?? '';
  assert.equal((fresh.match(/try await step\(\)/g) || []).length, 2, 'a step is tried at most twice');
  // The setup key leaves the clipboard and never reaches other devices.
  const views = code(read('ios/K12Stack/Views/SignInSecurityViews.swift'));
  assert.ok(/\.localOnly: true/.test(views) && /\.expirationDate:/.test(views), 'the setup key stays on this phone, briefly');
  assert.ok(!/Backend|ServerCall|URLSession/.test(views), 'the security screens reach the server only through the model');
  // Backups on the phone: status, history and Run now. Keys, destination, approvals and downloads stay on the website.
  const swiftAll = sourceSwift.map((f) => code(readFileSync(f, 'utf8'))).join('\n');
  for (const name of ['save_backup_settings', 'add_backup_key', 'approve_backup_key', 'retire_backup_key', 'approve_backup_storage',
    'backup_download', 'backup_storage_secret_save', 'save_mfa_rules']) {
    assert.ok(!new RegExp(`\\b${name}\\b`).test(swiftAll), `the phone must not call ${name}: it stays on the website`);
  }
  const routes = [...swiftAll.matchAll(/\.districtBackup\b([^)]*)/g)].map((m) => m[1]);
  assert.ok(/runNowRoute = "request"/.test(core) && routes.length > 0, 'Run now goes through district-backup');
  for (const r of routes) assert.ok(/^, route: BackupOverview\.runNowRoute,/.test(r), 'the phone reaches only Run now on district-backup');
  assert.ok(/BackupOverview\.websiteOnly/.test(views), 'the backups screen says what stays on the website');
});
