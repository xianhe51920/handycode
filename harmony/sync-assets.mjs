import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, '..');

const srcAssetsDir = path.join(repoRoot, 'app', 'src', 'main', 'assets');
const srcDrawableNodpi = path.join(repoRoot, 'app', 'src', 'main', 'res', 'drawable-nodpi');
const srcIconCandidates = [
  path.join(repoRoot, 'app', 'src', 'main', 'res', 'mipmap-xxxhdpi', 'ic_launcher.png'),
  path.join(repoRoot, 'app', 'src', 'main', 'res', 'mipmap-xxhdpi', 'ic_launcher.png'),
  path.join(repoRoot, 'design', 'icon-candidates', 'icon-02.png')
];

const dstRawAssets = path.join(__dirname, 'entry', 'src', 'main', 'resources', 'rawfile', 'assets');
const dstRawIcons = path.join(__dirname, 'entry', 'src', 'main', 'resources', 'rawfile', 'icons');
const dstAppScopeMedia = path.join(__dirname, 'AppScope', 'resources', 'base', 'media');
const dstEntryMedia = path.join(__dirname, 'entry', 'src', 'main', 'resources', 'base', 'media');

for (const dir of [dstRawAssets, dstRawIcons, dstAppScopeMedia, dstEntryMedia]) {
  fs.mkdirSync(dir, { recursive: true });
}

let copiedAssets = 0;
for (const entry of fs.readdirSync(srcAssetsDir, { withFileTypes: true })) {
  if (!entry.isFile()) continue;
  fs.copyFileSync(path.join(srcAssetsDir, entry.name), path.join(dstRawAssets, entry.name));
  copiedAssets += 1;
}

const iconFiles = ['ic_cainiao_official.webp', 'ic_taobao.png', 'ic_pinduoduo.png'];
let copiedIcons = 0;
for (const iconName of iconFiles) {
  const srcPath = path.join(srcDrawableNodpi, iconName);
  if (fs.existsSync(srcPath)) {
    fs.copyFileSync(srcPath, path.join(dstRawIcons, iconName));
    copiedIcons += 1;
  }
}

const appIconSrc = srcIconCandidates.find((candidate) => fs.existsSync(candidate));
if (!appIconSrc) {
  throw new Error('App launcher icon source PNG not found');
}
fs.copyFileSync(appIconSrc, path.join(dstAppScopeMedia, 'app_icon.png'));
fs.copyFileSync(appIconSrc, path.join(dstEntryMedia, 'app_icon.png'));
fs.copyFileSync(appIconSrc, path.join(dstEntryMedia, 'startIcon.png'));

console.log(`Synced ${copiedAssets} web assets, ${copiedIcons} platform icons, and app launcher icons.`);
