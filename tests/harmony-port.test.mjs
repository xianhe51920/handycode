import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, '..');
const androidAssetsDir = path.join(repoRoot, 'app', 'src', 'main', 'assets');
const harmonyRoot = path.join(repoRoot, 'harmony');
const harmonyRawAssetsDir = path.join(harmonyRoot, 'entry', 'src', 'main', 'resources', 'rawfile', 'assets');
const harmonyRawIconsDir = path.join(harmonyRoot, 'entry', 'src', 'main', 'resources', 'rawfile', 'icons');

function sha256(filePath) {
  return crypto.createHash('sha256').update(fs.readFileSync(filePath)).digest('hex');
}

test('HarmonyOS rawfile web assets stay byte-identical with Android shared assets', () => {
  const srcFiles = fs
    .readdirSync(androidAssetsDir, { withFileTypes: true })
    .filter((entry) => entry.isFile())
    .map((entry) => entry.name)
    .sort();

  assert.ok(srcFiles.length >= 20, `expected >= 20 shared web assets, got ${srcFiles.length}`);
  for (const name of srcFiles) {
    const srcPath = path.join(androidAssetsDir, name);
    const dstPath = path.join(harmonyRawAssetsDir, name);
    assert.ok(fs.existsSync(dstPath), `missing synced asset in HarmonyOS rawfile: ${name}`);
    assert.equal(sha256(dstPath), sha256(srcPath), `asset hash mismatch for ${name}`);
  }
});

test('HarmonyOS Stage descriptors enforce bundle version parity and least-privilege permissions', () => {
  const appJson = JSON.parse(fs.readFileSync(path.join(harmonyRoot, 'AppScope', 'app.json5'), 'utf8'));
  assert.equal(appJson.app.bundleName, 'com.fairycrane.handycode');
  assert.equal(appJson.app.versionCode, 41);
  assert.equal(appJson.app.versionName, '0.8.7');

  const moduleJson = JSON.parse(
    fs.readFileSync(path.join(harmonyRoot, 'entry', 'src', 'main', 'module.json5'), 'utf8')
  );
  const perms = (moduleJson.module.requestPermissions ?? []).map((p) => p.name);
  assert.deepEqual(perms, ['ohos.permission.INTERNET']);

  for (const icon of ['ic_cainiao_official.webp', 'ic_taobao.png', 'ic_pinduoduo.png']) {
    assert.ok(fs.existsSync(path.join(harmonyRawIconsDir, icon)), `missing platform icon: ${icon}`);
  }
});
