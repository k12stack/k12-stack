// CarPlay (Transportation 0279, 0246; Facilities 0277). Thomas, 2026-12-20: "Car play should support routing and
// student ridership in Transportaion and anything else a bus driver would need. It should also support Maintenace and
// IT technicians." These checks read the iPhone app's source and fail when CarPlay reaches past what it may:
// - Apple has not approved the app for CarPlay yet, so no entitlements file or CarPlay entitlement is added.
// - Texas Transportation Code 545.425(c): no rider's name while the bus moves. The moving screen is built only from
//   DriverDay.moving, which takes stop counts and a clock and nothing else.
// - Apple's driving task category: its own templates only, no map template, lists cut to 12, slow refreshes.
// - CarPlay calls only its five server functions, and no AI.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join, relative } from 'node:path';

const root = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const ios = join(root, 'ios');
const read = (p) => readFileSync(join(root, p), 'utf8');
// Comments go, except the MARK lines that name each part.
const code = (text) => text.replace(/^\s*\/\/(?! MARK:).*$/gm, '').replace(/\/\/\/.*$/gm, '');

function files(dir, test = () => true) {
  const out = [];
  for (const name of readdirSync(dir)) {
    const full = join(dir, name);
    if (statSync(full).isDirectory()) {
      if (['.build', 'DerivedData', 'build', '.swiftpm', 'K12Stack.xcodeproj'].includes(name)) continue;
      out.push(...files(full, test));
    } else if (test(full)) out.push(full);
  }
  return out;
}

const carplayFiles = files(join(ios, 'K12Stack', 'CarPlay'), (f) => f.endsWith('.swift'));
const carplay = carplayFiles.map((f) => code(readFileSync(f, 'utf8'))).join('\n');
const corePath = 'ios/Packages/K12StackCore/Sources/K12StackCore/CarPlay.swift';
const core = code(read(corePath));

// A Swift function's body, from its declaration to the closing brace at its own indentation.
function body(text, signature) {
  const start = text.indexOf(signature);
  assert.ok(start >= 0, `${signature} is missing`);
  const lineStart = text.lastIndexOf('\n', start) + 1;
  const indent = text.slice(lineStart, start).match(/^\s*/)[0];
  const end = text.indexOf(`\n${indent}}\n`, start);
  assert.ok(end > start, `the end of ${signature} was not found`);
  return text.slice(start, end);
}

// A part of a file between two MARK comments.
function section(text, mark) {
  const start = text.indexOf(`// MARK: ${mark}`);
  assert.ok(start >= 0, `MARK: ${mark} is missing`);
  const next = text.indexOf('// MARK:', start + 1);
  return text.slice(start, next < 0 ? undefined : next);
}

test('CarPlay is written, and lives in its own folder', () => {
  assert.ok(carplayFiles.length >= 1, 'ios/K12Stack/CarPlay has no Swift');
  assert.ok(/final class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate/.test(carplay));
  assert.ok(/@MainActor\s+final class CarPlaySceneDelegate/.test(carplay), 'the scene delegate runs on the main actor');
});

test('no entitlements file and no CarPlay entitlement until Apple approves the app', () => {
  // XcodeGen writes these three from project-widgets.yml, and ios/.gitignore keeps them out of the repository.
  const generated = ['Config/K12Stack.entitlements', 'Config/K12StackWidgets.entitlements', 'Config/K12StackShare.entitlements'];
  const ignored = read('ios/.gitignore');
  for (const file of files(ios, (f) => f.endsWith('.entitlements'))) {
    const name = relative(ios, file);
    assert.ok(generated.includes(name) && ignored.includes(name), `${name} is an entitlements file: add none until Apple approves CarPlay`);
    assert.ok(!/carplay/i.test(readFileSync(file, 'utf8')), `${name} carries a CarPlay entitlement`);
  }
  for (const file of files(ios, (f) => /\.(swift|plist|ya?ml|xcconfig|entitlements|json|strings|xcstrings)$/.test(f))) {
    assert.ok(!/com\.apple\.developer\.carplay/i.test(readFileSync(file, 'utf8')), `${relative(root, file)} names a CarPlay entitlement`);
  }
  for (const spec of ['ios/project.yml', 'ios/project-widgets.yml', 'codemagic.yaml']) {
    assert.ok(!/carplay/i.test(read(spec)), `${spec} changes the build for CarPlay: wait for Apple's approval`);
  }
});

test('the CarPlay scene is declared, and the app keeps its own window', () => {
  const plist = read('ios/Config/Info.plist');
  const manifest = plist.match(/<key>UIApplicationSceneManifest<\/key>\s*<dict>([\s\S]*?)\n\t<\/dict>/);
  assert.ok(manifest, 'UIApplicationSceneManifest is missing');
  assert.ok(/<key>UIApplicationSupportsMultipleScenes<\/key>\s*<false\/>/.test(manifest[1]), 'one window, as before');
  assert.ok(/<key>CPTemplateApplicationSceneSessionRoleApplication<\/key>\s*<array>\s*<dict>[\s\S]*<key>UISceneDelegateClassName<\/key>\s*<string>\$\(PRODUCT_MODULE_NAME\)\.CarPlaySceneDelegate<\/string>/.test(manifest[1]),
    'the CarPlay scene names its delegate');
  assert.ok(/<key>UISceneConfigurationName<\/key>\s*<string>CarPlay<\/string>/.test(manifest[1]));
  assert.ok(!/UIWindowSceneSessionRoleApplication/.test(manifest[1]), 'the SwiftUI app keeps its own window scene');
});

test('while the bus moves, the screen is built only from the core moving screen, which can reach no name', () => {
  // Core: the moving screen takes a run's stops and a minute, and nothing that holds a rider.
  const moving = body(core, 'public static func moving(');
  assert.ok(/public static func moving\(_ run: RunStops\?, at minute: Int\) -> CarPlayScreen/.test(moving), 'the moving screen takes stops and a clock only');
  assert.ok(!/RunRiders|Rider\b|student|tr_run_riders/.test(moving), 'the moving screen reaches for a rider');
  for (const type of ['public struct RunStop:', 'public struct RunStops:']) {
    assert.ok(!/RunRiders|Rider\b|student/.test(body(core, type)), `${type} can hold a rider`);
  }
  // The app: the moving screen's words come from DriverDay.moving and nothing else.
  const driverMoving = section(carplay, 'Driver, moving');
  assert.ok(/DriverDay\.moving\(/.test(driverMoving), 'the moving screen is not DriverDay.moving');
  assert.ok(!/Rider|tr_run_riders|riders\.riders|pushTemplate|presentTemplate/.test(driverMoving), 'the moving screen reaches past the next stop');
  for (const fn of ['private func driverMovingTemplate(', 'private func refreshMovingScreen(', 'private func speakMovingScreen(']) {
    assert.ok(/movingScreen\(\)/.test(body(carplay, fn)), `${fn} builds its words outside movingScreen()`);
  }
  const outside = carplay.replace(driverMoving, '');
  assert.ok(!/movingTemplate(\.items)?\s*=(?!=)\s*(?!nil\b)\S/.test(outside), 'the moving screen is changed outside its own section');
  assert.ok(/case \.driverMoving:\s*return driverMovingTemplate\(\)/.test(carplay), 'a moving driver sees the moving screen alone');
  assert.ok(/gate\.moving\s*\{?\s*\n?\s*next = roles\.driver \? Mode\.driverMoving/.test(carplay) || /else if gate\.moving \{\s*next = roles\.driver \? Mode\.driverMoving : Mode\.technicianMoving/.test(carplay),
    'a driver who moves gets the driver moving screen, even with work orders too');
});

test('rider names are asked for and shown only while the bus is stopped', () => {
  assert.equal((carplay.match(/\.tr_run_riders\b/g) || []).length, 1, 'riders are read in one place');
  const show = body(carplay, 'private func showRiders(');
  const ask = show.indexOf('.tr_run_riders');
  const guards = [...show.matchAll(/guard !gate\.moving/g)].map((m) => m.index);
  assert.ok(guards.length >= 2 && guards[0] < ask && guards[1] > ask, 'the bus is checked before asking and again once the names are back');
  assert.ok(/mode\?\.isStopped == true/.test(show), 'names go only onto a stopped screen');
  // Every screen opened from a list is opened only while stopped.
  for (const chunk of carplay.split(/\n    (?=private func |func )/)) {
    if (!/pushTemplate\(/.test(chunk)) continue;
    assert.ok(/!(self\.)?gate\.moving/.test(chunk), `a screen is opened without checking the vehicle is stopped:\n${chunk.slice(0, 120)}`);
  }
  // Motion comes from MileageTracker, the one place that reads location, and nothing is read here.
  assert.ok(!/CLLocationManager|CLLocationUpdate|import CoreLocation/.test(carplay), 'CarPlay reads location itself');
  assert.ok(/watchMotionForCarPlay\(true\)/.test(carplay) && /watchMotionForCarPlay\(false\)/.test(carplay), 'motion is watched only while connected');
  const gate = body(core, 'public static func isMoving(speed: Double?) -> Bool');
  assert.ok(/guard let speed, speed\.isFinite, speed >= 0 else \{ return true \}/.test(gate), 'an unknown speed counts as moving');
  assert.ok(/public private\(set\) var moving: Bool = true/.test(core), 'CarPlay starts as moving');
});

test('only driving task templates, and no map', () => {
  const allowed = new Set(['CPTabBarTemplate', 'CPListTemplate', 'CPGridTemplate', 'CPInformationTemplate', 'CPPointOfInterestTemplate',
    'CPAlertTemplate', 'CPActionSheetTemplate', 'CPVoiceControlTemplate', 'CPTemplate', 'CPInformationTemplateLayout',
    'CPTemplateApplicationScene', 'CPTemplateApplicationSceneDelegate']);
  for (const used of new Set(carplay.match(/\bCP\w*Template\w*\b/g) || [])) {
    assert.ok(allowed.has(used), `${used} is not a driving task template`);
  }
  for (const file of files(ios, (f) => f.endsWith('.swift'))) {
    const text = code(readFileSync(file, 'utf8'));
    assert.ok(!/CPMapTemplate|CPNavigationSession|CPTemplateApplicationDashboardScene/.test(text), `${relative(root, file)} draws a map in CarPlay`);
  }
  assert.ok(!/import MapKit|MKMapView|\bMap\(/.test(carplay), 'CarPlay draws no map of its own');
});

test('lists are cut to 12 and the server is read no faster than Apple allows', () => {
  assert.ok(/public static let listItems = 12\b/.test(core));
  const every = (name) => Number(new RegExp(`public static let ${name}: TimeInterval = (\\d+)`).exec(core)?.[1]);
  assert.ok(every('dataEvery') >= 10, 'data at most every 10 seconds');
  assert.ok(every('placesEvery') >= 60, 'places at most every 60 seconds');
  for (const line of carplay.split('\n').filter((l) => /: \[CPListItem\] = .*\.map \{/.test(l))) {
    assert.ok(/CarPlayLimits\.cap\(/.test(line), `a list is not cut to fit: ${line.trim()}`);
  }
  const sleeps = carplay.match(/Task\.sleep\([^)]*\)/g) || [];
  assert.ok(sleeps.length >= 1 && sleeps.every((s) => /CarPlayLimits\.dataEvery/.test(s)), 'the refresh waits the data limit');
  assert.ok(!/Timer\.scheduledTimer|CADisplayLink/.test(carplay));
  assert.ok(/timeIntervalSince\(lastLoad\) < CarPlayLimits\.placesEvery/.test(carplay), 'stops and campuses are read once a minute');
  assert.ok(/Date\(\)\.timeIntervalSince\(asked\) < CarPlayLimits\.dataEvery/.test(carplay), 'riders are read at most every 10 seconds');
});

test('CarPlay calls only its five server functions, and no AI', () => {
  const server = read('ios/Packages/K12StackCore/Sources/K12StackCore/Server.swift');
  const cases = [...server.match(/enum ServerCall[^{]*\{([\s\S]*?)\n\}/)[1].matchAll(/^\s*case\s+(\w+)/gm)].map((m) => m[1]);
  const may = ['tr_my_bus', 'tr_my_run_stops', 'tr_run_riders', 'my_work_orders', 'answer_step'];
  for (const name of may) assert.ok(cases.includes(name), `${name} is not a ServerCall`);
  const called = new Set(cases.filter((name) => new RegExp(`\\.${name}\\b`).test(carplay)));
  assert.deepEqual([...called].filter((name) => !may.includes(name)), [], 'CarPlay calls a function it may not');
  assert.deepEqual([...called].sort(), [...may].sort(), 'each of the five is used');
  assert.equal((carplay.match(/Backend\.shared\.call\(/g) || []).length, 1, 'the server is reached in one place');
  assert.ok(!/EdgeFunction|AppleIntelligence|LanguageModelSession|FoundationModels|HelpChat|wo-help|\.ai_|URLSession/.test(carplay + core),
    'CarPlay uses no AI and no other service');
  assert.ok(/"p_key": \.string\("facilities\.procedure"\), "p_op": \.string\("answer"\)/.test(core), 'help is the district\'s own procedure');
});

test('the car shows no note or message text and never asks for the phone', () => {
  assert.ok(!/order\.(note|detail)\b|\.note\b/.test(carplay), 'a work order note or detail is on the car screen');
  assert.ok(!/order\.(note|detail)\b/.test(section(core, 'A technician')), 'a work order note or detail is in the CarPlay words');
  const literals = [...(carplay + core).matchAll(/"((?:[^"\\\n]|\\.)*)"/g)].map((m) => m[1]);
  for (const words of literals) {
    assert.ok(!/open k12 stack|pick up|on your phone|open the app|unlock/i.test(words), `"${words}" asks for the phone`);
    assert.ok(!words.includes('!'), `"${words}" has an exclamation mark`);
  }
  assert.ok(/reportByRadio = "To report a problem, call dispatch on the radio\."/.test(core), 'a driver reports by radio');
});
