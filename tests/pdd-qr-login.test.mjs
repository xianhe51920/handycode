import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { runInNewContext } from 'node:vm';
import { parseHTML } from 'linkedom';

const script = readFileSync(new URL('../app/src/main/assets/pdd-qr-login.js', import.meta.url), 'utf8');

function fixture({ origin = 'https://m.pinduoduo.net', path = '/login.html', embedded = false, withFiber = true } = {}) {
 const { document, window: dom } = parseHTML(
  '<html><head></head><body><div id="main"><div id="login"><div class="main"><div class="login-box"><button id="phone">手机登录</button></div></div><div id="container" class="container"><button class="submit-button-login">返回</button></div></div></div></body></html>'
 );
 const logs = [];
 let showCalls = 0;
 let hideCalls = 0;
 const store = {
  isPCPlatform: false,
  qrcodeLoginConfig: { show: false },
  showQRCodeLoginPopup() {
   showCalls++;
  },
  hideQRCodeLogin() {
   hideCalls++;
   const qr = document.querySelector('.qr-code-login-container');
   if (qr && qr.parentNode) qr.parentNode.removeChild(qr);
  }
 };
 if (withFiber) {
  const loginNode = document.getElementById('login');
  loginNode.__reactFiber$xyz = {
   memoizedProps: {},
   return: {
    memoizedProps: { store }
   }
  };
 }
 const window = { top: null };
 window.top = embedded ? {} : window;
 const context = {
  window,
  document,
  location: { origin, pathname: path },
  MutationObserver: dom.MutationObserver,
  console: {
   info(msg) { logs.push(String(msg)); },
   log() {},
   warn() {},
   error() {}
  },
  setTimeout: (fn) => { if (typeof fn === 'function') fn(); return 1; }
 };
 runInNewContext(script, context);
 return {
  window,
  document,
  context,
  logs,
  store,
  get showCalls() { return showCalls; },
  get hideCalls() { return hideCalls; }
 };
}

// 1. Store unlock + fallback button + idempotence + one-click arming
const f = fixture();
assert.equal(f.store.isPCPlatform, true, 'Unlocks store.isPCPlatform');
assert.equal(f.store.qrcodeLoginConfig.show, true, 'Enables store.qrcodeLoginConfig.show');
const fallbackBtn = f.document.querySelector('#login .main .login-box .hc-pdd-qrcode-fallback');
assert.ok(fallbackBtn, 'Fallback QR button inserted when official button is not rendered yet');
assert.equal(fallbackBtn.textContent, '一键扫码登录', 'Fallback button displays one-click QR label');
fallbackBtn.dispatchEvent(new f.document.defaultView.Event('click'));
assert.equal(f.showCalls, 1, 'Clicking fallback button invokes store.showQRCodeLoginPopup()');

runInNewContext(script, f.context);
assert.equal(f.document.querySelectorAll('#hc-pdd-qr-style').length, 1, 'Style injected once');
assert.equal(f.document.querySelectorAll('.hc-pdd-qrcode-fallback').length, 1, 'Fallback button not duplicated');

// 2. QR container loading mask -> ready -> auto-dispatch once -> manual retry -> back() -> resume safety
const qrContainer = f.document.createElement('div');
qrContainer.className = 'qr-code-login-container';
qrContainer.innerHTML =
 '<div class="qr-code-login-header"><div class="back-btn"></div></div>' +
 '<div class="qr-code-login-content">' +
 '  <div class="qr-code-area">' +
 '    <div class="qr-code-wrapper">' +
 '      <div class="qr-code-mask"><span class="text">二维码加载中</span></div>' +
 '      <div class="qr-code-inner"><img class="qr-code-box" src="data:image/png;base64,iVBORw0KGgoAAAANSUhEUg==" /></div>' +
 '    </div>' +
 '  </div>' +
 '</div>';
f.document.getElementById('login').appendChild(qrContainer);
f.window.HandyPddQrLogin.sync();

const saveBtn = f.document.querySelector('.hc-pdd-qr-save-open');
assert.ok(saveBtn, 'Save-and-open button mounted inside QR container');
assert.equal(saveBtn.disabled, true, 'Button disabled while loading mask is present');
assert.ok(f.logs.includes('__HANDYCODE_PDD_LOGIN_MODAL__:open'), 'Modal open state reported');
assert.equal(
 f.logs.filter((m) => m.startsWith('__HANDYCODE_PDD_QR_SAVE_OPEN__:')).length,
 0,
 'Auto-dispatch does NOT fire while loading mask is present'
);

const mask = qrContainer.querySelector('.qr-code-mask');
mask.parentNode.removeChild(mask);
f.window.HandyPddQrLogin.sync();
assert.equal(saveBtn.disabled, false, 'Button enabled once mask clears and base64 PNG img is present');
assert.equal(saveBtn.textContent, '重新保存并打开拼多多扫码', 'Button switches to retry label after auto-dispatch');
assert.equal(
 f.logs.filter((m) => m === '__HANDYCODE_PDD_QR_SAVE_OPEN__:iVBORw0KGgoAAAANSUhEUg==').length,
 1,
 'Auto-dispatch emits base64 QR payload exactly once when QR renders'
);

// Repeated sync() / onResume() must never re-fire auto-dispatch
f.window.HandyPddQrLogin.sync();
f.window.HandyPddQrLogin.onResume();
assert.equal(
 f.logs.filter((m) => m.startsWith('__HANDYCODE_PDD_QR_SAVE_OPEN__:')).length,
 1,
 'Repeated sync() and onResume() do not re-trigger auto-dispatch'
);

// Manual retry still works on demand
saveBtn.dispatchEvent(new f.document.defaultView.Event('click'));
assert.equal(
 f.logs.filter((m) => m === '__HANDYCODE_PDD_QR_SAVE_OPEN__:iVBORw0KGgoAAAANSUhEUg==').length,
 2,
 'Manual click on retry button emits base64 QR payload'
);

assert.equal(f.window.HandyPddQrLogin.back(), true, 'back() closes open QR modal and returns true');
assert.equal(f.hideCalls, 1, 'hideQRCodeLogin() invoked');
assert.equal(f.document.querySelector('.qr-code-login-container'), null, 'QR modal removed');
assert.ok(f.logs.includes('__HANDYCODE_PDD_LOGIN_MODAL__:closed'), 'Modal closed state reported');
assert.equal(f.window.HandyPddQrLogin.back(), false, 'back() returns false when no modal is open');

// 3. Official .qrcode-login button text upgrade + single-click auto-dispatch + back() cancels pending auto-dispatch
const official = fixture();
const officialBtn = official.document.createElement('div');
officialBtn.className = 'qrcode-login';
const officialSpan = official.document.createElement('span');
officialSpan.textContent = '扫码登录';
officialBtn.appendChild(officialSpan);
official.document.querySelector('#login .main .login-box').appendChild(officialBtn);
official.window.HandyPddQrLogin.sync();
assert.equal(officialSpan.textContent, '一键扫码登录', 'Official button label upgraded to one-click QR login');
assert.equal(official.document.querySelector('.hc-pdd-qrcode-fallback'), null, 'Fallback removed once official button renders');

officialBtn.dispatchEvent(new official.document.defaultView.Event('click'));
const loadingQr = official.document.createElement('div');
loadingQr.className = 'qr-code-login-container';
loadingQr.innerHTML =
 '<div class="qr-code-login-content"><div class="qr-code-area"><div class="qr-code-wrapper">' +
 '<div class="qr-code-mask"></div>' +
 '</div></div></div>';
official.document.getElementById('login').appendChild(loadingQr);
official.window.HandyPddQrLogin.sync();
assert.equal(official.window.HandyPddQrLogin.back(), true, 'back() closes loading QR modal');

// Mounting an unclicked QR modal after back() must NOT auto-dispatch
const passiveQr = official.document.createElement('div');
passiveQr.className = 'qr-code-login-container';
passiveQr.innerHTML =
 '<div class="qr-code-login-content"><div class="qr-code-area"><div class="qr-code-wrapper">' +
 '<div class="qr-code-inner"><img class="qr-code-box" src="data:image/png;base64,iVBORw0KGgoAAAANSUhEUg==" /></div>' +
 '</div></div></div>';
official.document.getElementById('login').appendChild(passiveQr);
official.window.HandyPddQrLogin.sync();
assert.equal(
 official.logs.filter((m) => m.startsWith('__HANDYCODE_PDD_QR_SAVE_OPEN__:')).length,
 0,
 'Pending auto-dispatch cleared after back()'
);
assert.equal(
 official.document.querySelector('.hc-pdd-qr-save-open').textContent,
 '保存二维码并打开拼多多扫码',
 'Button retains manual label when not auto-dispatched'
);

// 4. onResume refreshes expired QR without triggering auto-dispatch
const expiredQr = f.document.createElement('div');
expiredQr.className = 'qr-code-login-container';
expiredQr.innerHTML =
 '<div class="qr-code-login-content"><div class="qr-code-area"><div class="qr-code-wrapper">' +
 '<div class="qr-code-mask"><button class="refresh-btn">刷新</button></div>' +
 '</div></div></div>';
let refreshed = 0;
expiredQr.querySelector('.refresh-btn').addEventListener('click', () => { refreshed++; });
f.document.getElementById('login').appendChild(expiredQr);
f.window.HandyPddQrLogin.onResume();
assert.equal(refreshed, 1, 'onResume clicks expired QR refresh button');
assert.equal(
 f.logs.filter((m) => m.startsWith('__HANDYCODE_PDD_QR_SAVE_OPEN__:')).length,
 2,
 'onResume refresh does not fire extra auto-dispatch'
);

// 5. Scope guards: wrong path, wrong origin, iframe
for (const opts of [
 { path: '/mdkd/package' },
 { origin: 'https://m.pinduoduo.net.evil.example' },
 { embedded: true }
]) {
 const out = fixture(opts);
 assert.equal(out.window.HandyPddQrLogin, undefined);
 assert.equal(out.document.getElementById('hc-pdd-qr-style'), null);
 assert.equal(out.store.isPCPlatform, false);
}

console.log('PASS: PDD one-click QR auto-dispatch, retry/back/resume guards, and scope isolation');
