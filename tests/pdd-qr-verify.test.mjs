import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { runInNewContext } from 'node:vm';

const script = readFileSync(new URL('../app/src/main/assets/pdd-qr-verify.js', import.meta.url), 'utf8');

function createHarness({
 origin = 'https://m.pinduoduo.net',
 pathname = '/psnl_verification.html',
 search = '?VerifyAuthToken=vat_123&secret_key=sk_456&ticket=tk_789&from=qr_code_login',
 embedded = false,
 onFallbackTicket = null
} = {}) {
 let now = 10000;
 let nextTimerId = 1;
 const timers = new Map();
 const sentRequests = [];
 const replacedUrls = [];

 class MockXHR {
  constructor() {
   this._listeners = {};
   this.status = 0;
   this.responseText = '';
   this.withCredentials = false;
   this._headers = {};
  }
  addEventListener(type, fn) {
   (this._listeners[type] = this._listeners[type] || []).push(fn);
  }
  setRequestHeader(k, v) {
   this._headers[k] = v;
  }
  open(method, url) {
   this._method = method;
   this._url = url;
  }
  send(body) {
   const record = { xhr: this, method: this._method, url: this._url, body: body ? String(body) : '' };
   sentRequests.push(record);
   if (this.__hcBypass && typeof onFallbackTicket === 'function') {
    const res = onFallbackTicket(record);
    this.status = res.status;
    this.responseText = res.responseText;
    this.emit('loadend');
   }
  }
  emit(type) {
   for (const fn of this._listeners[type] || []) fn.call(this);
  }
 }

 const mainEl = {
  __reactFiber$abc: {
   memoizedProps: {
    store: {
     createAntiCrawler() {
      return Promise.resolve({
       messagePack(opts) {
        assert.equal(opts && opts.antiVersion, 'v2');
        return 'anti_v2_mock';
       }
      });
     }
    }
   }
  },
  querySelectorAll() { return []; }
 };

 const window = {};
 window.top = embedded ? {} : window;

 const context = {
  window,
  document: {
   body: {},
   getElementById(id) { return id === 'main' ? mainEl : null; }
  },
  location: {
   origin,
   pathname,
   search,
   replace(url) { replacedUrls.push(String(url)); }
  },
  XMLHttpRequest: MockXHR,
  Date: { now: () => now },
  setTimeout(fn, ms) {
   const id = nextTimerId++;
   timers.set(id, { fn, at: now + (ms || 0) });
   return id;
  },
  clearTimeout(id) {
   timers.delete(id);
  }
 };

 runInNewContext(script, context);

 function advance(ms) {
  const target = now + ms;
  while (true) {
   let earliestId = null;
   let earliestAt = Infinity;
   for (const [id, entry] of timers.entries()) {
    if (entry.at <= target && entry.at < earliestAt) {
     earliestAt = entry.at;
     earliestId = id;
    }
   }
   if (earliestId == null) break;
   const entry = timers.get(earliestId);
   timers.delete(earliestId);
   now = entry.at;
   entry.fn();
  }
  now = target;
 }

 return { window, MockXHR, sentRequests, replacedUrls, advance };
}

// 1. Official auth/ticket succeeds with empty body -> redirects to ENTRY after 150ms
{
 const h = createHarness();
 const xhr = new h.MockXHR();
 xhr.open('POST', '/proxy/api/api/sigerus/auth/ticket?pdduid=0');
 xhr.send('{}');
 xhr.status = 200;
 xhr.responseText = '';
 xhr.emit('loadend');
 assert.equal(h.replacedUrls.length, 0, 'Does not redirect before 150ms grace delay');
 h.advance(160);
 assert.deepEqual(h.replacedUrls, ['https://m.pinduoduo.net/mdkd/package?tab=ID_CODE']);
}

// 2. Official auth/ticket returns error_code 54002 -> must not redirect
{
 const h = createHarness();
 const xhr = new h.MockXHR();
 xhr.open('POST', 'api/sigerus/auth/ticket');
 xhr.send('{}');
 xhr.status = 200;
 xhr.responseText = JSON.stringify({ error_code: 54002, error_msg: 'need verify' });
 xhr.emit('loadend');
 h.advance(500);
 assert.equal(h.replacedUrls.length, 0);
}

// 3. user_verify succeeds but official page fails to call auth/ticket -> 700ms fallback calls auth/ticket & redirects
{
 const h = createHarness({
  onFallbackTicket(req) {
   const parsed = JSON.parse(req.body);
   assert.equal(parsed.verify_auth_token, 'vat_123');
   assert.equal(parsed.secret_key, 'sk_456');
   assert.equal(parsed.ticket, 'tk_789');
   assert.equal(parsed.add_cookie, true);
   assert.equal(parsed.status, 1);
   assert.equal(parsed.anti_content, 'anti_v2_mock');
   return { status: 200, responseText: '{}' };
  }
 });
 const verifyXhr = new h.MockXHR();
 verifyXhr.open('POST', '/proxy/api/api/phantom/user_verify?pdduid=0');
 verifyXhr.send('{}');
 verifyXhr.status = 200;
 verifyXhr.responseText = JSON.stringify({ e: true, content: 'encrypted' });
 verifyXhr.emit('loadend');

 h.advance(710);
 // Flush promise microtasks for createAntiCrawler()
 await new Promise((resolve) => setImmediate(resolve));
 assert.equal(h.sentRequests.length, 2, 'Fallback auth/ticket sent');
 h.advance(160);
 assert.deepEqual(h.replacedUrls, ['https://m.pinduoduo.net/mdkd/package?tab=ID_CODE']);
}

// 4. Scope guards: non-qr_code_login, non-verification path, wrong origin, iframe
for (const opts of [
 { search: '?VerifyAuthToken=vat_123&from=phone_login' },
 { pathname: '/login.html' },
 { origin: 'https://m.pinduoduo.net.evil.example' },
 { embedded: true }
]) {
 const out = createHarness(opts);
 assert.equal(out.window.HandyPddQrVerify, undefined);
}

console.log('PASS: PDD QR verify ticket redirect, error_code guard, user_verify fallback, and scope isolation');
