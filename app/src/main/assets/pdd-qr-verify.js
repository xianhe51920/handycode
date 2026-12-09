;(function () {
 'use strict';
 if (window.top !== window || location.origin !== 'https://m.pinduoduo.net') return;
 if (location.pathname !== '/psnl_verification.html' && location.pathname !== '/login_verification.html') return;

 function parseQuery(search) {
  var out = Object.create(null);
  var raw = typeof search === 'string' && search.charAt(0) === '?' ? search.slice(1) : (search || '');
  if (!raw) return out;
  var parts = raw.split('&');
  for (var i = 0; i < parts.length; i++) {
   var pair = parts[i];
   if (!pair) continue;
   var idx = pair.indexOf('=');
   var k = idx === -1 ? pair : pair.slice(0, idx);
   var v = idx === -1 ? '' : pair.slice(idx + 1);
   try { k = decodeURIComponent(k.replace(/\+/g, ' ')); } catch (e) {}
   try { v = decodeURIComponent(v.replace(/\+/g, ' ')); } catch (e) {}
   if (k) out[k] = v;
  }
  return out;
 }

 var query = parseQuery(location.search);
 var verifyAuthToken = query.VerifyAuthToken || query.verify_auth_token || '';
 var secretKey = query.secret_key || '';
 var ticket = query.ticket || '';
 if (query.from !== 'qr_code_login' || !verifyAuthToken || !secretKey || !ticket) return;
 if (window.HandyPddQrVerify) return;
 window.HandyPddQrVerify = true;

 var ENTRY_URL = 'https://m.pinduoduo.net/mdkd/package?tab=ID_CODE';
 var TICKET_PATH = 'api/sigerus/auth/ticket';
 var sawTicketAt = 0;
 var fallbackTimer = null;
 var redirected = false;
 var fallbackInFlight = false;

 function redirectEntryAfter(delayMs) {
  if (redirected) return;
  redirected = true;
  if (fallbackTimer) {
   clearTimeout(fallbackTimer);
   fallbackTimer = null;
  }
  setTimeout(function () {
   location.replace(ENTRY_URL);
  }, delayMs);
 }

 function parseJsonSafe(text) {
  if (!text || typeof text !== 'string') return null;
  var trimmed = text.trim();
  if (!trimmed) return null;
  try {
   return JSON.parse(trimmed);
  } catch (e) {
   return null;
  }
 }

 function isTicketSuccess(status, responseText) {
  if (status < 200 || status >= 300) return false;
  var data = parseJsonSafe(responseText);
  if (data && data.error_code && +data.error_code !== 0) return false;
  if (data && 'code' in data && +data.code !== 0) return false;
  return true;
 }

 function isVerifySuccess(status, responseText) {
  if (status < 200 || status >= 300) return false;
  var data = parseJsonSafe(responseText);
  if (data && 'code' in data && +data.code !== 0) return false;
  if (data && data.error_code && +data.error_code !== 0) return false;
  return true;
 }

 function inspectFiberForStore(rootFiber) {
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
   if (propsStore && typeof propsStore.createAntiCrawler === 'function') return propsStore;
   var stateStore = fiber.stateNode && fiber.stateNode.props && fiber.stateNode.props.store;
   if (stateStore && typeof stateStore.createAntiCrawler === 'function') return stateStore;
   if (depth < 40) {
    if (fiber.return) queue.push({ fiber: fiber.return, depth: depth + 1 });
    if (fiber.child) queue.push({ fiber: fiber.child, depth: depth + 1 });
    if (fiber.sibling) queue.push({ fiber: fiber.sibling, depth: depth + 1 });
   }
  }
  return null;
 }

 function findVerifyStore() {
  var roots = [];
  var mainEl = document.getElementById('main');
  if (mainEl) roots.push(mainEl);
  if (document.body) roots.push(document.body);
  if (mainEl && typeof mainEl.querySelectorAll === 'function') {
   var children = mainEl.querySelectorAll('*');
   for (var i = 0; i < children.length && i < 40; i++) roots.push(children[i]);
  }
  for (var r = 0; r < roots.length; r++) {
   var node = roots[r];
   if (!node || typeof node !== 'object') continue;
   var keys = Object.keys(node);
   for (var k = 0; k < keys.length; k++) {
    var key = keys[k];
    if (/^__react(?:Fiber|InternalInstance)\$/.test(key)) {
     var found = inspectFiberForStore(node[key]);
     if (found) return found;
    } else if (key === '_reactRootContainer') {
     var container = node[key];
     var internal = container && (container._internalRoot || container);
     var foundRoot = inspectFiberForStore(internal && internal.current);
     if (foundRoot) return foundRoot;
    }
   }
  }
  return null;
 }

 var XHR = typeof XMLHttpRequest === 'function' ? XMLHttpRequest : null;
 var origOpen = XHR && XHR.prototype && XHR.prototype.open;
 var origSend = XHR && XHR.prototype && XHR.prototype.send;

 function sendFallbackTicket(antiContent) {
  if (redirected || !XHR) return;
  try {
   var xhr = new XHR();
   xhr.__hcBypass = true;
   origOpen.call(xhr, 'POST', '/proxy/api/api/sigerus/auth/ticket?pdduid=0', true);
   xhr.withCredentials = true;
   if (typeof xhr.setRequestHeader === 'function') {
    xhr.setRequestHeader('Content-Type', 'application/json;charset=UTF-8');
   }
   xhr.addEventListener('loadend', function () {
    fallbackInFlight = false;
    if (isTicketSuccess(xhr.status, xhr.responseText)) {
     redirectEntryAfter(150);
    }
   });
   origSend.call(xhr, JSON.stringify({
    verify_auth_token: verifyAuthToken,
    secret_key: secretKey,
    ticket: ticket,
    add_cookie: true,
    status: 1,
    anti_content: antiContent || ''
   }));
  } catch (e) {
   fallbackInFlight = false;
  }
 }

 function runFallbackTicket() {
  if (redirected || fallbackInFlight) return;
  fallbackInFlight = true;
  var store = findVerifyStore();
  if (!store || typeof store.createAntiCrawler !== 'function') {
   fallbackInFlight = false;
   return;
  }
  Promise.resolve(store.createAntiCrawler()).then(function (anti) {
   return anti && typeof anti.messagePack === 'function' ? anti.messagePack({ antiVersion: 'v2' }) : '';
  }).then(function (antiContent) {
   if (redirected) {
    fallbackInFlight = false;
    return;
   }
   sendFallbackTicket(antiContent);
  }).catch(function () {
   fallbackInFlight = false;
  });
 }

 if (XHR && typeof origOpen === 'function' && typeof origSend === 'function') {
  XHR.prototype.open = function (method, url) {
   if (!this.__hcBypass) {
    this.__hcUrl = url ? String(url) : '';
   }
   return origOpen.apply(this, arguments);
  };
  XHR.prototype.send = function () {
   var self = this;
   var url = self.__hcUrl || '';
   if (!self.__hcBypass && !self.__hcListening && url) {
    if (url.indexOf(TICKET_PATH) !== -1) {
     self.__hcListening = true;
     sawTicketAt = Date.now();
     if (fallbackTimer) {
      clearTimeout(fallbackTimer);
      fallbackTimer = null;
     }
     self.addEventListener('loadend', function () {
      sawTicketAt = Date.now();
      if (isTicketSuccess(self.status, self.responseText)) {
       redirectEntryAfter(150);
      }
     });
    } else if (url.indexOf('api/phantom/user_verify') !== -1 || url.indexOf('api/phantom/challenge_verify') !== -1) {
     self.__hcListening = true;
     self.addEventListener('loadend', function () {
      if (!isVerifySuccess(self.status, self.responseText)) return;
      var verifyTs = Date.now();
      if (fallbackTimer) clearTimeout(fallbackTimer);
      fallbackTimer = setTimeout(function () {
       fallbackTimer = null;
       if (sawTicketAt >= verifyTs || redirected) return;
       runFallbackTicket();
      }, 700);
     });
    }
   }
   return origSend.apply(this, arguments);
  };
 }
})();
