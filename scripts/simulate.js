#!/usr/bin/env node
/**
 * Run MUKLadder on this computer in one step (Windows, macOS or Linux):
 *
 *   1. start the Firebase Emulator Suite (or reuse one that is running),
 *   2. seed the demo accounts and ladder,
 *   3. boot an Android emulator (or reuse one that is running),
 *   4. `flutter run` the app on it, connected to the local emulators.
 *
 * Nothing touches the real Firebase project. Quit the app with `q` (or
 * Ctrl+C); Firebase emulators started by this script are stopped, the
 * Android emulator is left open so the next run starts faster.
 *
 * Usage (from the repository root):
 *   node scripts/simulate.js                  # demo accounts
 *   node scripts/simulate.js --seed=season    # 2026 season snapshot
 *   node scripts/simulate.js --seed=none      # keep existing data
 *   node scripts/simulate.js --avd=Pixel_10a  # choose the Android emulator
 *   node scripts/simulate.js --device=emulator-5556
 *   node scripts/simulate.js -- --profile     # extra `flutter run` flags
 */

'use strict';

const { spawn, spawnSync } = require('node:child_process');
const fs = require('node:fs');
const http = require('node:http');
const os = require('node:os');
const path = require('node:path');

const projectId = 'mukladder-4351c';
const root = path.join(__dirname, '..');
const isWindows = process.platform === 'win32';
const logDir = path.join(root, 'build', 'simulate');
const firebaseLog = path.join(logDir, 'firebase-emulators.log');
const seeds = {
  demo: 'create-test-users.js',
  season: 'seed-real-mukladder-2026.js',
  none: null,
};

function parseArgs(argv) {
  const options = { seed: 'demo', avd: '', device: '', flutterArgs: [] };
  const split = argv.indexOf('--');
  const own = split === -1 ? argv : argv.slice(0, split);
  if (split !== -1) options.flutterArgs = argv.slice(split + 1);
  for (const arg of own) {
    const [key, value = ''] = arg.split('=');
    if (key === '--seed') options.seed = value;
    else if (key === '--avd') options.avd = value;
    else if (key === '--device') options.device = value;
    else if (key === '-h' || key === '--help') {
      console.log(fs.readFileSync(__filename, 'utf8').split('*/')[0]);
      process.exit(0);
    } else fail(`Unknown option ${arg}. Run with --help.`);
  }
  if (!(options.seed in seeds)) {
    fail(`--seed must be one of: ${Object.keys(seeds).join(', ')}.`);
  }
  return options;
}

function step(message) {
  console.log(`\n▶ ${message}`);
}

class SimulateError extends Error {}

// Throws so `finally` blocks still stop anything this script started.
function fail(message) {
  throw new SimulateError(message);
}

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

// Windows tools such as flutter.bat and firebase.cmd need a shell.
function run(command, args, options = {}) {
  return spawnSync(command, args, {
    cwd: root,
    encoding: 'utf8',
    shell: isWindows,
    ...options,
  });
}

function hasCommand(command, versionFlag = '--version') {
  const result = run(command, [versionFlag], { stdio: 'ignore' });
  return !result.error && result.status === 0;
}

function checkTools() {
  step('Checking tools');
  const missing = [
    ['flutter', '--version', 'Flutter SDK (docs/SETUP.md)'],
    ['firebase', '--version', 'Firebase CLI: npm install -g firebase-tools'],
    ['java', '-version', 'Java 21 or newer (needed by the Firebase emulators)'],
  ].filter(([command, flag]) => !hasCommand(command, flag));
  if (missing.length > 0) {
    fail(
      'Missing tools:\n' +
        missing.map(([command, , hint]) => `  - ${command}: ${hint}`).join('\n'),
    );
  }
  console.log('  flutter, firebase and java found');
}

function installFunctionDependencies() {
  if (fs.existsSync(path.join(root, 'functions', 'node_modules'))) return;
  step('Installing Cloud Functions dependencies (first run only)');
  const result = run('npm', ['ci'], {
    cwd: path.join(root, 'functions'),
    stdio: 'inherit',
  });
  if (result.status !== 0) fail('npm ci in functions/ failed.');
}

function emulatorHubIsUp() {
  return new Promise((resolve) => {
    const request = http.get(
      { host: '127.0.0.1', port: 4400, path: '/emulators', timeout: 2000 },
      (response) => {
        response.resume();
        resolve(response.statusCode === 200);
      },
    );
    request.on('error', () => resolve(false));
    request.on('timeout', () => {
      request.destroy();
      resolve(false);
    });
  });
}

async function startFirebaseEmulators() {
  step('Starting the Firebase emulators');
  if (await emulatorHubIsUp()) {
    console.log('  already running, reusing them');
    return null;
  }
  fs.mkdirSync(logDir, { recursive: true });
  const log = fs.createWriteStream(firebaseLog);
  const child = spawn(
    'firebase',
    ['emulators:start', '--project', projectId],
    { cwd: root, shell: isWindows, stdio: ['ignore', 'pipe', 'pipe'] },
  );
  let output = '';
  let ready = false;
  let exited = false;
  const collect = (chunk) => {
    log.write(chunk);
    if (!ready) output += chunk.toString();
  };
  child.stdout.on('data', collect);
  child.stderr.on('data', collect);
  child.on('exit', () => {
    exited = true;
  });

  const deadline = Date.now() + 5 * 60 * 1000;
  while (!output.includes('All emulators ready')) {
    if (exited || Date.now() > deadline) {
      child.kill();
      const tail = output.trim().split('\n').slice(-20).join('\n');
      fail(
        `The Firebase emulators did not start. Last output:\n${tail}\n` +
          `Full log: ${firebaseLog}\n` +
          'If a download was cut off, see "Local Firebase emulators" in ' +
          'docs/SETUP.md. If a port is busy, close the other emulator run.',
      );
    }
    await sleep(1000);
  }
  ready = true;
  output = '';
  console.log('  ready (UI http://127.0.0.1:4000, log build/simulate/)');
  return child;
}

function seedData(seed) {
  const script = seeds[seed];
  if (!script) return;
  step(`Seeding ${seed === 'season' ? 'the 2026 season' : 'demo'} data`);
  const result = spawnSync(process.execPath, [path.join(__dirname, script)], {
    cwd: root,
    stdio: 'inherit',
  });
  if (result.status !== 0) fail(`${script} failed.`);
}

function androidSdk() {
  const candidates = [
    process.env.ANDROID_HOME,
    process.env.ANDROID_SDK_ROOT,
    isWindows && process.env.LOCALAPPDATA
      ? path.join(process.env.LOCALAPPDATA, 'Android', 'Sdk')
      : null,
    path.join(os.homedir(), 'Library', 'Android', 'sdk'),
    path.join(os.homedir(), 'Android', 'Sdk'),
  ].filter(Boolean);
  const sdk = candidates.find((dir) =>
    fs.existsSync(path.join(dir, 'platform-tools')),
  );
  if (!sdk) {
    fail(
      'Android SDK not found. Install Android Studio, or set ANDROID_HOME ' +
        'to the SDK folder.',
    );
  }
  const exe = isWindows ? '.exe' : '';
  return {
    adb: path.join(sdk, 'platform-tools', `adb${exe}`),
    emulator: path.join(sdk, 'emulator', `emulator${exe}`),
  };
}

function runningEmulators(adb) {
  const result = spawnSync(adb, ['devices'], { encoding: 'utf8' });
  return (result.stdout || '')
    .split('\n')
    .slice(1)
    .map((line) => line.trim().split(/\s+/))
    .filter(([serial, state]) => serial.startsWith('emulator-') && state === 'device')
    .map(([serial]) => serial);
}

// `sys.boot_completed` alone is not enough: an overloaded emulator can
// report it while the package manager (needed to install the app) is down.
function isBooted(adb, serial) {
  const shell = (...args) =>
    spawnSync(adb, ['-s', serial, 'shell', ...args], {
      encoding: 'utf8',
      timeout: 15000,
    }).stdout || '';
  return (
    shell('getprop', 'sys.boot_completed').trim() === '1' &&
    shell('pm', 'path', 'android').includes('package:')
  );
}

async function androidDevice(requestedAvd) {
  step('Finding an Android emulator');
  const sdk = androidSdk();
  const running = runningEmulators(sdk.adb).filter((serial) =>
    isBooted(sdk.adb, serial),
  );
  if (running.length > 0 && !requestedAvd) {
    console.log(`  using ${running[0]}, already running`);
    return running[0];
  }

  if (!fs.existsSync(sdk.emulator)) {
    fail('The Android Emulator is not installed (Android Studio > SDK Manager).');
  }
  const avds = spawnSync(sdk.emulator, ['-list-avds'], { encoding: 'utf8' })
    .stdout.split('\n')
    .map((line) => line.trim())
    .filter((line) => line && !line.startsWith('INFO'));
  if (avds.length === 0) {
    fail(
      'No Android virtual device exists. Create one in Android Studio > ' +
        'Device Manager, then run this again.',
    );
  }
  const avd = requestedAvd || avds[0];
  if (!avds.includes(avd)) {
    fail(`No AVD named ${avd}. Available: ${avds.join(', ')}.`);
  }

  console.log(`  booting ${avd} (the first boot can take a few minutes)`);
  const before = new Set(runningEmulators(sdk.adb));
  // Detached so the emulator stays open after this script ends.
  spawn(sdk.emulator, ['-avd', avd, '-no-snapshot-save', '-no-audio'], {
    detached: true,
    stdio: 'ignore',
  }).unref();

  const deadline = Date.now() + 6 * 60 * 1000;
  while (Date.now() < deadline) {
    await sleep(3000);
    const serial = runningEmulators(sdk.adb).find((s) => !before.has(s));
    if (serial && isBooted(sdk.adb, serial)) {
      console.log(`  ${avd} is ready as ${serial}`);
      return serial;
    }
  }
  return fail(`${avd} did not finish booting within six minutes.`);
}

function runApp(device, flutterArgs) {
  step(`Running the app on ${device}`);
  console.log(
    '  sign in as player1@mukladder.test / player123 or ' +
      'admin@mukladder.test / admin123\n' +
      '  press r to hot reload, q to quit',
  );
  return new Promise((resolve) => {
    const child = spawn('flutter', ['run', '-d', device, ...flutterArgs], {
      cwd: root,
      shell: isWindows,
      stdio: 'inherit',
    });
    child.on('exit', (code) => resolve(code ?? 0));
  });
}

async function stopFirebaseEmulators(child) {
  if (!child || child.exitCode !== null) return;
  step('Stopping the Firebase emulators');
  if (isWindows) {
    spawnSync('taskkill', ['/pid', String(child.pid), '/T', '/F'], {
      stdio: 'ignore',
    });
    return;
  }
  child.kill('SIGINT');
  for (let i = 0; i < 30 && child.exitCode === null; i += 1) {
    await sleep(500);
  }
  if (child.exitCode === null) child.kill('SIGKILL');
}

async function main() {
  const options = parseArgs(process.argv.slice(2));
  // Ctrl+C reaches `flutter run` and the emulators directly; wait for them
  // to exit and clean up instead of quitting this script first.
  process.on('SIGINT', () => {});

  checkTools();
  installFunctionDependencies();
  const firebase = await startFirebaseEmulators();
  try {
    seedData(options.seed);
    const device = options.device || (await androidDevice(options.avd));
    process.exitCode = await runApp(device, options.flutterArgs);
  } finally {
    await stopFirebaseEmulators(firebase);
  }
}

main().catch((error) => {
  console.error(
    `\n✖ ${error instanceof SimulateError ? error.message : error.stack}`,
  );
  process.exit(1);
});
