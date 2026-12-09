;(function () {
 'use strict';
 if (window.top !== window || location.origin !== 'https://m.pinduoduo.net' || location.pathname !== '/login.html') return;
 if (window.HandyPddQrLogin) {
  window.HandyPddQrLogin.sync();
  return;
 }

 var STYLE_ID = 'hc-pdd-qr-style';
 var ACTIONS_CLASS = 'hc-pdd-qr-actions';
 var BTN_CLASS = 'hc-pdd-qr-save-open';
 var FALLBACK_CLASS = 'hc-pdd-qrcode-fallback';
 var PREFIX = 'data:image/png;base64,';
 var MAX_BASE64_LEN = 512000;
 var AUTO_DISPATCH_TIMEOUT_MS = 15000;
 var cachedStore = null;
 var lastModalOpen = null;
 var autoDispatchPending = false;
 var autoDispatchArmedAt = 0;
 var autoDispatchedForModal = false;
 var hadQrContainer = false;
 var queued = false;
 var syncing = false;

 var css = '\n'
  + '.qr-code-login-container{z-index:30!important}\n'
  + '.qr-code-login-container .qr-code-login-content{padding-bottom:.48rem!important}\n'
  + '.qr-code-login-container .qr-code-wrapper{background:#ffffff!important;padding:8px!important;box-sizing:border-box!important;border-radius:10px!important}\n'
  + '.hc-pdd-qr-actions{width:100%;max-width:300px;margin:20px auto 0;padding:0 20px;box-sizing:border-box;text-align:center}\n'
  + '.hc-pdd-qr-save-open{display:block;width:100%;min-height:44px;padding:11px 16px;border:none;border-radius:8px;background:#e02e24;color:#ffffff;font-size:15px;font-weight:600;line-height:1.3;cursor:pointer}\n'
  + '.hc-pdd-qr-save-open:active:not(:disabled){background:#c51e14}\n'
  + '.hc-pdd-qr-save-open:disabled{background:#d4d8df;color:#6f7785;cursor:default}\n'
  + '.hc-pdd-qr-guide{margin:10px 0 0;font-size:12px;line-height:1.65;color:#58595b;text-align:center;white-space:normal}\n'
  + 'html[data-hc-theme="dark"] .qr-code-login-container{background:#0f1218!important;color:#e6eaf2!important}\n'
  + 'html[data-hc-theme="dark"] .qr-code-login-container .qr-code-login-header .back-btn .back-btn-icon{color:#e6eaf2!important;fill:currentColor!important}\n'
  + 'html[data-hc-theme="dark"] .qr-code-login-container .qr-code-login-header .title{color:#e6eaf2!important}\n'
  + 'html[data-hc-theme="dark"] .qr-code-login-container .qr-code-tips .tip-line{color:#9aa4b5!important}\n'
  + 'html[data-hc-theme="dark"] .qr-code-login-container .qr-code-mask{background:rgba(24,28,36,0.94)!important;color:#e6eaf2!important}\n'
  + 'html[data-hc-theme="dark"] .qr-code-login-container .qr-code-mask .mask-content .text,'
  + 'html[data-hc-theme="dark"] .qr-code-login-container .qr-code-mask .refresh-btn,'
  + 'html[data-hc-theme="dark"] .qr-code-login-container .success-area .success-text{color:#e6eaf2!important}\n'
  + 'html[data-hc-theme="dark"] .hc-pdd-qr-save-open:disabled{background:#232834;color:#8a94a6}\n'
  + 'html[data-hc-theme="dark"] .hc-pdd-qr-guide{color:#9aa4b5}\n'
  + 'html[data-hc-theme="dark"] #login .main .login-box .qrcode-login:active{background-color:rgba(224,46,36,0.14)!important;color:#ff6b63!important}\n';

 function isValidStore(candidate) {
  return !!candidate && typeof candidate === 'object'
   && typeof candidate.showQRCodeLoginPopup === 'function'
   && typeof candidate.hideQRCodeLogin === 'function';
 }

 function inspectFiber(rootFiber) {
  if (!rootFiber || typeof rootFiber !== 'object') return null;
  var visited = [];
  var queue = [{ fiber: rootFiber, depth: 0 }];
  while (queue.length > 0 && visited.length < 180) {
   var item = queue.shift();
   var fiber = item.fiber;
   var depth = item.depth;
   if (!fiber || typeof fiber !== 'object' || visited.indexOf(fiber) !== -1) continue;
   visited.push(fiber);
   var propsStore = fiber.memoizedProps && fiber.memoizedProps.store;
   if (isValidStore(propsStore)) return propsStore;
   var stateStore = fiber.stateNode && fiber.stateNode.props && fiber.stateNode.props.store;
   if (isValidStore(stateStore)) return stateStore;
   if (depth < 40) {
    if (fiber.return) queue.push({ fiber: fiber.return, depth: depth + 1 });
    if (fiber.child) queue.push({ fiber: fiber.child, depth: depth + 1 });
    if (fiber.sibling) queue.push({ fiber: fiber.sibling, depth: depth + 1 });
   }
  }
  return null;
 }

 function findLoginStore() {
  if (isValidStore(cachedStore)) return cachedStore;
  var roots = [];
  var loginEl = document.getElementById('login');
  var mainEl = document.getElementById('main');
  if (loginEl) roots.push(loginEl);
  if (mainEl && mainEl !== loginEl) roots.push(mainEl);
  if (loginEl && typeof loginEl.querySelectorAll === 'function') {
   var children = loginEl.querySelectorAll('*');
   for (var i = 0; i < children.length && i < 40; i++) roots.push(children[i]);
  }
  if (mainEl && typeof mainEl.querySelectorAll === 'function') {
   var mainChildren = mainEl.querySelectorAll('*');
   for (var j = 0; j < mainChildren.length && j < 40; j++) roots.push(mainChildren[j]);
  }
  for (var r = 0; r < roots.length; r++) {
   var node = roots[r];
   if (!node || typeof node !== 'object') continue;
   var keys = Object.keys(node);
   for (var k = 0; k < keys.length; k++) {
    var key = keys[k];
    if (/^__react(?:Fiber|InternalInstance)\$/.test(key)) {
     var found = inspectFiber(node[key]);
     if (found) { cachedStore = found; return found; }
    } else if (key === '_reactRootContainer') {
     var container = node[key];
     var internal = container && (container._internalRoot || container);
     var foundRoot = inspectFiber(internal && internal.current);
     if (foundRoot) { cachedStore = foundRoot; return foundRoot; }
    }
   }
  }
  return null;
 }

 function armAutoDispatch() {
  autoDispatchPending = true;
  autoDispatchArmedAt = Date.now();
  autoDispatchedForModal = false;
 }

 function emitSaveOpen(payload) {
  if (payload && payload.length > 0 && payload.length < MAX_BASE64_LEN) {
   console.info('__HANDYCODE_PDD_QR_SAVE_OPEN__:' + payload);
  }
 }

 function unlockQrEntry() {
  var store = findLoginStore();
  if (!store) return null;
  if (!store.qrcodeLoginConfig || !store.qrcodeLoginConfig.show) {
   store.qrcodeLoginConfig = Object.assign({}, store.qrcodeLoginConfig || {}, { show: true });
  }
  if (!store.isPCPlatform) {
   store.isPCPlatform = true;
  }
  var loginBox = document.querySelector('#login .main .login-box');
  if (loginBox) {
   var officialBtns = loginBox.querySelectorAll('.qrcode-login:not(.' + FALLBACK_CLASS + ')');
   var fallbackBtn = loginBox.querySelector('.' + FALLBACK_CLASS);
   if (officialBtns.length > 0) {
    if (fallbackBtn && fallbackBtn.parentNode) fallbackBtn.parentNode.removeChild(fallbackBtn);
    for (var o = 0; o < officialBtns.length; o++) {
     var officialBtn = officialBtns[o];
     var officialLabel = (officialBtn.querySelector && officialBtn.querySelector('span')) || officialBtn;
     if (officialLabel && officialLabel.textContent && officialLabel.textContent.trim() === '扫码登录') {
      officialLabel.textContent = '一键扫码登录';
     }
     if (!officialBtn.__hcQrBound) {
      officialBtn.__hcQrBound = true;
      officialBtn.addEventListener('click', armAutoDispatch);
     }
    }
   } else if (!fallbackBtn) {
    var btn = document.createElement('div');
    btn.className = 'qrcode-login ' + FALLBACK_CLASS;
    var span = document.createElement('span');
    span.textContent = '一键扫码登录';
    btn.appendChild(span);
    btn.addEventListener('click', function () {
     var current = findLoginStore();
     if (current && typeof current.showQRCodeLoginPopup === 'function') {
      armAutoDispatch();
      current.showQRCodeLoginPopup();
     }
    });
    loginBox.appendChild(btn);
   }
  }
  return store;
 }

 function ensureStyle() {
  if (document.getElementById(STYLE_ID)) return;
  var parent = document.head || document.documentElement;
  if (!parent) return;
  var style = document.createElement('style');
  style.id = STYLE_ID;
  style.textContent = css;
  parent.appendChild(style);
 }

 function readQrBase64(container) {
  if (!container) return '';
  var img = container.querySelector('.qr-code-wrapper img.qr-code-box') || container.querySelector('.qr-code-wrapper img');
  if (img) {
   var src = (typeof img.getAttribute === 'function' ? img.getAttribute('src') : '') || img.src || '';
   if (src.indexOf(PREFIX) === 0) {
    var imgData = src.slice(PREFIX.length).trim();
    if (imgData && imgData.length < MAX_BASE64_LEN) return imgData;
   }
  }
  var canvas = container.querySelector('.qr-code-wrapper canvas');
  if (canvas && typeof canvas.toDataURL === 'function') {
   try {
    var url = canvas.toDataURL('image/png') || '';
    if (url.indexOf(PREFIX) === 0) {
     var canvasData = url.slice(PREFIX.length).trim();
     if (canvasData && canvasData.length < MAX_BASE64_LEN) return canvasData;
    }
   } catch (e) {}
  }
  return '';
 }

 function setButtonState(button, disabled, text, qrBase64) {
  if (button.disabled !== disabled) button.disabled = disabled;
  if (button.textContent !== text) button.textContent = text;
  if (qrBase64) {
   if (button.dataset.qrBase64 !== qrBase64) button.dataset.qrBase64 = qrBase64;
  } else if ('qrBase64' in button.dataset) {
   delete button.dataset.qrBase64;
  }
 }

 function enhanceQrContainer() {
  var container = document.querySelector('.qr-code-login-container');
  if (!container) {
   if (hadQrContainer) {
    hadQrContainer = false;
    autoDispatchPending = false;
    autoDispatchedForModal = false;
   }
   return;
  }
  hadQrContainer = true;
  var content = container.querySelector('.qr-code-login-content');
  if (!content) return;
  var actions = content.querySelector('.' + ACTIONS_CLASS);
  if (!actions) {
   actions = document.createElement('div');
   actions.className = ACTIONS_CLASS;
   var btn = document.createElement('button');
   btn.type = 'button';
   btn.className = BTN_CLASS;
   btn.addEventListener('click', function () {
    if (btn.disabled) return;
    var activeContainer = document.querySelector('.qr-code-login-container');
    var payload = readQrBase64(activeContainer) || btn.dataset.qrBase64 || '';
    emitSaveOpen(payload);
   });
   var guide = document.createElement('p');
   guide.className = 'hc-pdd-qr-guide';
   guide.textContent = '二维码就绪后会自动存图并跳转拼多多「扫一扫」→ 点「相册」选第一张图确认，即可与拼多多 App 同时在线不互挤。';
   actions.appendChild(btn);
   actions.appendChild(guide);
   var qrArea = content.querySelector('.qr-code-area');
   if (qrArea && qrArea.nextSibling) {
    content.insertBefore(actions, qrArea.nextSibling);
   } else {
    content.appendChild(actions);
   }
  }
  var button = actions.querySelector('.' + BTN_CLASS);
  if (!button) return;
  var successArea = container.querySelector('.success-area');
  var mask = container.querySelector('.qr-code-mask');
  if (successArea) {
   autoDispatchPending = false;
   setButtonState(button, true, '扫码成功，正在登录…', '');
   return;
  }
  if (mask) {
   var hasRefresh = !!mask.querySelector('.refresh-btn');
   if (hasRefresh) autoDispatchPending = false;
   setButtonState(button, true, hasRefresh ? '二维码已失效，请点上方刷新' : '二维码加载中…', '');
   return;
  }
  var base64 = readQrBase64(container);
  if (base64) {
   if (autoDispatchPending) {
    autoDispatchPending = false;
    if (Date.now() - autoDispatchArmedAt <= AUTO_DISPATCH_TIMEOUT_MS) {
     autoDispatchedForModal = true;
     emitSaveOpen(base64);
    }
   }
   setButtonState(button, false, autoDispatchedForModal ? '重新保存并打开拼多多扫码' : '保存二维码并打开拼多多扫码', base64);
  } else {
   setButtonState(button, true, '二维码加载中…', '');
  }
 }

 function isPhoneContainerOpen() {
  var el = document.getElementById('container');
  return !!(el && el.style && el.style.top === '0%');
 }

 function syncModalState() {
  var modalOpen = !!document.querySelector('.qr-code-login-container') || isPhoneContainerOpen();
  if (modalOpen !== lastModalOpen) {
   lastModalOpen = modalOpen;
   console.info('__HANDYCODE_PDD_LOGIN_MODAL__:' + (modalOpen ? 'open' : 'closed'));
  }
 }

 function sync() {
  queued = false;
  if (syncing || !document.documentElement || location.pathname !== '/login.html') return;
  syncing = true;
  try {
   ensureStyle();
   unlockQrEntry();
   enhanceQrContainer();
   syncModalState();
  } finally {
   syncing = false;
  }
 }

 function back() {
  var qrContainer = document.querySelector('.qr-code-login-container');
  if (qrContainer) {
   autoDispatchPending = false;
   autoDispatchedForModal = false;
   hadQrContainer = false;
   var store = findLoginStore();
   if (store && typeof store.hideQRCodeLogin === 'function') {
    store.hideQRCodeLogin();
   } else {
    var backBtn = qrContainer.querySelector('.qr-code-login-header .back-btn');
    if (backBtn && typeof backBtn.click === 'function') backBtn.click();
   }
   sync();
   return true;
  }
  if (isPhoneContainerOpen()) {
   var backButton = document.querySelector('#container .submit-button-login');
   if (backButton && typeof backButton.click === 'function') backButton.click();
   sync();
   return true;
  }
  return false;
 }

 function onResume() {
  autoDispatchPending = false;
  sync();
  var qrContainer = document.querySelector('.qr-code-login-container');
  if (qrContainer) {
   var refreshBtn = qrContainer.querySelector('.qr-code-mask .refresh-btn');
   if (refreshBtn && typeof refreshBtn.click === 'function') refreshBtn.click();
  }
 }

 function isOwnNode(node) {
  if (!node || node.nodeType !== 1) return false;
  if (node.id === STYLE_ID) return true;
  if (node.classList && (node.classList.contains(ACTIONS_CLASS) || node.classList.contains(FALLBACK_CLASS))) return true;
  return !!(node.closest && node.closest('.' + ACTIONS_CLASS + ',#' + STYLE_ID + ',.' + FALLBACK_CLASS));
 }

 function isOwnMutation(record) {
  if (record.type === 'childList') {
   var i;
   var added = record.addedNodes || [];
   var removed = record.removedNodes || [];
   if (added.length === 0 && removed.length === 0) return false;
   for (i = 0; i < added.length; i++) if (!isOwnNode(added[i])) return false;
   for (i = 0; i < removed.length; i++) if (!isOwnNode(removed[i])) return false;
   return true;
  }
  return isOwnNode(record.target);
 }

 if (typeof MutationObserver === 'function') {
  new MutationObserver(function (records) {
   if (syncing || queued) return;
   var relevant = records.some(function (r) {
    return !isOwnMutation(r);
   });
   if (!relevant) return;
   queued = true;
   setTimeout(sync, 0);
  }).observe(document.documentElement || document, {
   childList: true,
   subtree: true,
   attributes: true,
   attributeFilter: ['style', 'src', 'class']
  });
 }

 window.HandyPddQrLogin = {
  sync: sync,
  back: back,
  onResume: onResume
 };
 sync();
})();
