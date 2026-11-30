import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const tmpRoot = fs.mkdtempSync(path.join(os.tmpdir(), 'handycode-harmony-ut-'));

const hypiumShim = `
import assert from 'node:assert/strict';

const suites = [];
let currentSuite = null;

export function describe(name, fn) {
  const prev = currentSuite;
  const suite = { name, tests: [] };
  suites.push(suite);
  currentSuite = suite;
  fn();
  currentSuite = prev;
}

export function it(name, _filter, fn) {
  if (!currentSuite) throw new Error('it() called outside describe()');
  currentSuite.tests.push({ name, fn });
}

export function expect(actual) {
  return {
    assertTrue() {
      assert.equal(actual, true, \`Expected true, got \${String(actual)}\`);
    },
    assertFalse() {
      assert.equal(actual, false, \`Expected false, got \${String(actual)}\`);
    },
    assertEqual(expected) {
      assert.deepEqual(actual, expected);
    }
  };
}

export async function runAllRegisteredSuites() {
  let passed = 0;
  for (const suite of suites) {
    for (const t of suite.tests) {
      await t.fn();
      passed += 1;
      console.log(\`  PASS [\${suite.name}] \${t.name}\`);
    }
  }
  return passed;
}
`;

function copyEtsTreeAsMts(srcDir, dstDir) {
  fs.mkdirSync(dstDir, { recursive: true });
  for (const entry of fs.readdirSync(srcDir, { withFileTypes: true })) {
    const srcPath = path.join(srcDir, entry.name);
    if (entry.isDirectory()) {
      copyEtsTreeAsMts(srcPath, path.join(dstDir, entry.name));
      continue;
    }
    if (!entry.name.endsWith('.ets')) continue;
    const raw = fs.readFileSync(srcPath, 'utf8');
    // Skip ArkUI/ArkWeb runtime-only modules when running pure common/test modules
    if (raw.includes('@kit.')) continue;

    // Convert TypeScript parameter properties/enums cleanly for Node strip-types
    let transformed = raw
      .replace(/from\s+(['"])(\.[^'"]+)\1/g, (_m, q, rel) => `from ${q}${rel}.mts${q}`)
      .replace(/from\s+['"]@ohos\/hypium['"]/g, "from '../hypium-shim.mjs'")
      .replace(/export\s+enum\s+AppThemeMode\s*\{[\s\S]*?\}/g,
        'export const AppThemeMode = { FOLLOW_SYSTEM: 0, LIGHT: 1, DARK: 2 } as const;');

    const outName = entry.name.replace(/\.ets$/, '.mts');
    fs.writeFileSync(path.join(dstDir, outName), transformed, 'utf8');
  }
}

try {
  fs.writeFileSync(path.join(tmpRoot, 'hypium-shim.mjs'), hypiumShim, 'utf8');
  copyEtsTreeAsMts(
    path.join(__dirname, 'entry', 'src', 'main', 'ets', 'common'),
    path.join(tmpRoot, 'main', 'ets', 'common')
  );
  copyEtsTreeAsMts(
    path.join(__dirname, 'entry', 'src', 'test'),
    path.join(tmpRoot, 'test')
  );

  const listMod = await import(pathToFileURL(path.join(tmpRoot, 'test', 'List.test.mts')).href);
  const shimMod = await import(pathToFileURL(path.join(tmpRoot, 'hypium-shim.mjs')).href);
  listMod.default();
  const total = await shimMod.runAllRegisteredSuites();
  assert.ok(total >= 8, `Expected at least 8 ArkTS unit test cases, ran ${total}`);
  console.log(`PASS: ${total} HarmonyOS ArkTS Hypium unit test specs verified.`);
} finally {
  fs.rmSync(tmpRoot, { recursive: true, force: true });
}
