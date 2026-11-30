export interface HttpsUrlParts {
  readonly host: string;
  readonly path: string;
  readonly query: string;
}

export class UrlPolicy {
  static readonly LOCAL_LOGOUT_ACTION: string = 'https://handycode.invalid/actions/logout';
  static readonly PDD_IDENTITY_APP_LINK: string = 'pinduoduo://com.xunmeng.pinduoduo/mdkd/package?tab=ID_CODE';
  static readonly TAOBAO_ENTRY: string =
    'https://pages-fast.m.taobao.com/wow/z/uniapp/1011717/last-mile-fe/end-collect-platform/identity-code';
  static readonly TAOBAO_PARCELS_ENTRY: string =
    'https://pages-fast.m.taobao.com/wow/z/uniapp/1100333/last-mile-fe/m-end-school-tab/home';
  static readonly TAOBAO_ADD_PACKAGE_ENTRY: string =
    'https://pages-fast.m.taobao.com/wow/z/uniapp/1011717/last-mile-fe/end-collect-platform/school-search-ssr?from=XY&openFrom=emptyPackage';
  static readonly PDD_ENTRY: string = 'https://m.pinduoduo.net/mdkd/package?tab=ID_CODE';
  static readonly CAINIAO_ENTRY: string = 'https://page.cainiao.com/cn-app-web/identity-code/index.html#/';
  static readonly CAINIAO_PATH: string = '/cn-app-web/identity-code/index.html';

  private static readonly ALLOWED_HOSTS: string[] = [
    'taobao.com',
    'tmall.com',
    'alipay.com',
    'cainiao.com',
    'alibaba.com'
  ];

  private static readonly TAOBAO_PHONE_RE: RegExp =
    /^\/wow\/z\/uniapp\/1011717\/last-mile-fe\/end-collect-platform\/phone-manage(?:-ssr|-xy-ssr)?$/;
  private static readonly TAOBAO_ADD_PHONE_RE: RegExp =
    /^\/wow\/z\/uniapp\/1011717\/last-mile-fe\/end-collect-platform\/add-friend-phone(?:-ssr)?$/;
  private static readonly TAOBAO_ADD_PACKAGE_RE: RegExp =
    /^\/wow\/z\/uniapp\/1011717\/last-mile-fe\/end-collect-platform\/school-search(?:-ssr)?$/;
  private static readonly PDD_APP_BUNDLE_RE: RegExp =
    /^\/mdkd\/mdkd\/_next\/static\/chunks\/pages\/_app-[0-9a-f]+\.js$/;
  private static readonly PDD_IDENTITY_CHUNK_RE: RegExp =
    /^\/mdkd\/mdkd\/_next\/static\/chunks\/(?:1235|8173)-[0-9a-f]+\.js$/;
  private static readonly PDD_PARCELS_CHUNK_RE: RegExp =
    /^\/mdkd\/mdkd\/_next\/static\/chunks\/(?:8905|5709|5685)-[0-9a-f]+\.js$/;
  private static readonly PDD_NUMERIC_CHUNK_RE: RegExp =
    /^\/mdkd\/mdkd\/_next\/static\/chunks\/[0-9]+-[0-9a-f]+\.js$/;
  private static readonly PDD_STATIC_JS_RE: RegExp =
    /^\/mdkd\/mdkd\/_next\/static\/chunks\/.+(?:[-.])[0-9a-f]+\.js$/;
  private static readonly PDD_STATIC_CSS_RE: RegExp =
    /^\/mdkd\/mdkd\/_next\/static\/css\/(?:.+[-.])?[0-9a-f]+\.css$/;
  private static readonly CAINIAO_LOGIN_PATH_RE: RegExp = /^.*\/login(?:[./].*)?$/;
  private static readonly TAOBAO_AUTH_PATH_RE: RegExp = /(?:^|\/)(?:login|punish|verify|baxia)(?:[./_-]|$)/;

  static isAllowed(raw: string | null | undefined): boolean {
    const parts = UrlPolicy.httpsComponents(raw);
    if (parts === null) {
      return false;
    }
    const host = parts.host.toLowerCase();
    for (let i = 0; i < UrlPolicy.ALLOWED_HOSTS.length; i++) {
      const domain = UrlPolicy.ALLOWED_HOSTS[i];
      if (host === domain || host.endsWith('.' + domain)) {
        return true;
      }
    }
    return false;
  }

  static isPddAllowed(raw: string | null | undefined): boolean {
    const parts = UrlPolicy.httpsComponents(raw);
    return parts !== null && parts.host.toLowerCase() === 'm.pinduoduo.net';
  }

  static isTaobaoPhonePage(raw: string | null | undefined): boolean {
    const parts = UrlPolicy.httpsComponents(raw);
    return parts !== null &&
      parts.host.toLowerCase() === 'pages-fast.m.taobao.com' &&
      UrlPolicy.TAOBAO_PHONE_RE.test(parts.path);
  }

  static isTaobaoAddPhonePage(raw: string | null | undefined): boolean {
    const parts = UrlPolicy.httpsComponents(raw);
    return parts !== null &&
      parts.host.toLowerCase() === 'pages-fast.m.taobao.com' &&
      UrlPolicy.TAOBAO_ADD_PHONE_RE.test(parts.path);
  }

  static isTaobaoAddPackagePage(raw: string | null | undefined): boolean {
    const parts = UrlPolicy.httpsComponents(raw);
    return parts !== null &&
      parts.host.toLowerCase() === 'pages-fast.m.taobao.com' &&
      UrlPolicy.TAOBAO_ADD_PACKAGE_RE.test(parts.path);
  }

  static isPddLoginPage(raw: string | null | undefined): boolean {
    const parts = UrlPolicy.httpsComponents(raw);
    return parts !== null && parts.host.toLowerCase() === 'm.pinduoduo.net' && parts.path === '/login.html';
  }

  static isPddPackagePage(raw: string | null | undefined): boolean {
    const parts = UrlPolicy.httpsComponents(raw);
    return parts !== null && parts.host.toLowerCase() === 'm.pinduoduo.net' && parts.path === '/mdkd/package';
  }

  static isPddAddPackagePage(raw: string | null | undefined): boolean {
    const parts = UrlPolicy.httpsComponents(raw);
    return parts !== null && parts.host.toLowerCase() === 'm.pinduoduo.net' && parts.path === '/mdkd/add-package';
  }

  static isPddPhonePage(raw: string | null | undefined): boolean {
    const parts = UrlPolicy.httpsComponents(raw);
    return parts !== null && parts.host.toLowerCase() === 'm.pinduoduo.net' && parts.path === '/mdkd/cellPhoneList';
  }

  static isPddAppBundle(raw: string | null | undefined): boolean {
    const parts = UrlPolicy.httpsComponents(raw);
    return parts !== null &&
      parts.host.toLowerCase() === 'pfile.pddpic.com' &&
      UrlPolicy.PDD_APP_BUNDLE_RE.test(parts.path);
  }

  static pddRefreshPart(raw: string | null | undefined): string | null {
    const parts = UrlPolicy.httpsComponents(raw);
    if (parts === null || parts.host.toLowerCase() !== 'pfile.pddpic.com') {
      return null;
    }
    if (UrlPolicy.PDD_IDENTITY_CHUNK_RE.test(parts.path)) {
      return 'identity';
    }
    if (UrlPolicy.PDD_PARCELS_CHUNK_RE.test(parts.path)) {
      return 'parcels';
    }
    return null;
  }

  static isPddNumericChunk(raw: string | null | undefined): boolean {
    const parts = UrlPolicy.httpsComponents(raw);
    return parts !== null &&
      parts.host.toLowerCase() === 'pfile.pddpic.com' &&
      UrlPolicy.PDD_NUMERIC_CHUNK_RE.test(parts.path);
  }

  static isPddImmutableStaticAsset(raw: string | null | undefined): boolean {
    const parts = UrlPolicy.httpsComponents(raw);
    if (parts === null || parts.host.toLowerCase() !== 'pfile.pddpic.com') {
      return false;
    }
    const p = parts.path;
    if (p.indexOf('..') >= 0) {
      return false;
    }
    if (UrlPolicy.PDD_APP_BUNDLE_RE.test(p) || UrlPolicy.PDD_NUMERIC_CHUNK_RE.test(p)) {
      return false;
    }
    return UrlPolicy.PDD_STATIC_JS_RE.test(p) || UrlPolicy.PDD_STATIC_CSS_RE.test(p);
  }

  static opensPddIdentity(
    current: string | null | undefined,
    target: string | null | undefined,
    mainFrame: boolean,
    gesture: boolean
  ): boolean {
    return mainFrame && gesture && UrlPolicy.isPddLoginPage(current) && target === UrlPolicy.PDD_IDENTITY_APP_LINK;
  }

  static isCainiaoEntry(raw: string | null | undefined): boolean {
    const parts = UrlPolicy.httpsComponents(raw);
    return parts !== null &&
      UrlPolicy.isAllowed(raw) &&
      parts.host.toLowerCase() === 'page.cainiao.com' &&
      parts.path === UrlPolicy.CAINIAO_PATH;
  }

  static isCainiaoLoginPage(raw: string | null | undefined): boolean {
    if (!UrlPolicy.isAllowed(raw)) {
      return false;
    }
    const parts = UrlPolicy.httpsComponents(raw);
    if (parts === null) {
      return false;
    }
    const host = parts.host.toLowerCase();
    if (host.startsWith('login.') || host.startsWith('passport.')) {
      return true;
    }
    return UrlPolicy.CAINIAO_LOGIN_PATH_RE.test(parts.path);
  }

  static isTaobaoIdentityEntry(raw: string | null | undefined): boolean {
    if (!UrlPolicy.isAllowed(raw)) {
      return false;
    }
    const actual = UrlPolicy.httpsComponents(raw);
    const expected = UrlPolicy.httpsComponents(UrlPolicy.TAOBAO_ENTRY);
    if (actual === null || expected === null) {
      return false;
    }
    const host = actual.host.toLowerCase();
    if (host !== 'pages-fast.m.taobao.com' && host !== 'pages.m.taobao.com') {
      return false;
    }
    let normalized = actual.path;
    if (normalized.length > 1 && normalized.endsWith('/')) {
      normalized = normalized.slice(0, normalized.length - 1);
    }
    return normalized === expected.path;
  }

  static isTaobaoAuthUrl(raw: string | null | undefined): boolean {
    if (!UrlPolicy.isAllowed(raw)) {
      return false;
    }
    const parts = UrlPolicy.httpsComponents(raw);
    if (parts === null) {
      return false;
    }
    const host = parts.host.toLowerCase();
    if (
      host.startsWith('login.') ||
      host.startsWith('passport.') ||
      host.startsWith('aq.') ||
      host.startsWith('sec.')
    ) {
      return true;
    }
    return UrlPolicy.TAOBAO_AUTH_PATH_RE.test(parts.path.toLowerCase());
  }

  static httpsComponents(raw: string | null | undefined): HttpsUrlParts | null {
    if (raw === null || raw === undefined || raw.length === 0 || raw.length > 8192) {
      return null;
    }
    for (let i = 0; i < raw.length; i++) {
      const code = raw.charCodeAt(i);
      if (code <= 0x20 || code === 0x7f || code === 0x5c) {
        return null;
      }
    }
    if (raw.length < 9 || raw.slice(0, 8).toLowerCase() !== 'https://') {
      return null;
    }
    let authEnd = raw.length;
    for (let i = 8; i < raw.length; i++) {
      const ch = raw.charAt(i);
      if (ch === '/' || ch === '?' || ch === '#') {
        authEnd = i;
        break;
      }
    }
    const authority = raw.slice(8, authEnd);
    if (authority.length === 0 || authority.indexOf('@') >= 0) {
      return null;
    }
    let host = authority;
    if (authority.startsWith('[')) {
      const closeBracket = authority.indexOf(']');
      if (closeBracket < 0) {
        return null;
      }
      const rest = authority.slice(closeBracket + 1);
      if (rest.length > 0) {
        if (rest !== ':443') {
          return null;
        }
        host = authority.slice(0, closeBracket + 1);
      }
    } else {
      const colonIdx = authority.indexOf(':');
      if (colonIdx >= 0) {
        const portStr = authority.slice(colonIdx + 1);
        if (portStr !== '443') {
          return null;
        }
        host = authority.slice(0, colonIdx);
      }
      if (!/^[a-zA-Z0-9.-]+$/.test(host)) {
        return null;
      }
    }
    if (host.length === 0) {
      return null;
    }
    let path = '';
    let query = '';
    if (authEnd < raw.length) {
      const tail = raw.slice(authEnd);
      const hashIdx = tail.indexOf('#');
      const withoutHash = hashIdx >= 0 ? tail.slice(0, hashIdx) : tail;
      const qIdx = withoutHash.indexOf('?');
      if (qIdx >= 0) {
        path = withoutHash.slice(0, qIdx);
        query = withoutHash.slice(qIdx + 1);
      } else {
        path = withoutHash;
      }
    }
    return {
      host: host,
      path: path,
      query: query
    };
  }
}
