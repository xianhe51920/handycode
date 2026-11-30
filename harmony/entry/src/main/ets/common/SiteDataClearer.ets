import { webview } from '@kit.ArkWeb';
import { LogoutSites } from './LogoutSites';
import { PddBundleCache } from './PddBundleCache';
import { UrlPolicy } from './UrlPolicy';

export class SiteDataClearer {
  static readonly shared: SiteDataClearer = new SiteDataClearer();
  private busy: boolean = false;

  get isBusy(): boolean {
    return this.busy;
  }

  clearHttpCache(controller?: webview.WebviewController): void {
    PddBundleCache.clearAll();
    if (controller !== undefined) {
      try {
        controller.removeCache(true);
      } catch (_err) {
        // Controller may not be attached yet
      }
    }
  }

  async clear(page: number): Promise<void> {
    const domains = LogoutSites.domains(page);
    if (domains.length === 0) {
      return;
    }
    this.busy = true;
    try {
      const targetOrigins: Set<string> = new Set<string>(LogoutSites.seedOrigins(page));
      try {
        const origins = await webview.WebStorage.getOrigins();
        for (let i = 0; i < origins.length; i++) {
          const originStr = origins[i].origin;
          const parts = UrlPolicy.httpsComponents(originStr);
          if (parts !== null && LogoutSites.matches(parts.host, domains)) {
            targetOrigins.add('https://' + parts.host.toLowerCase());
            try {
              webview.WebStorage.deleteOrigin(originStr);
            } catch (_err) {
              // Ignore per-origin storage deletion errors
            }
          }
        }
      } catch (_err) {
        // WebStorage may have no origins yet
      }

      targetOrigins.forEach((origin: string) => {
        SiteDataClearer.expireOriginCookies(origin, domains);
      });

      try {
        await webview.WebCookieManager.saveCookieAsync();
      } catch (_err) {
        // Ignore cookie persistence errors
      }

      if (page === 2) {
        PddBundleCache.clearAll();
      }
    } finally {
      this.busy = false;
    }
  }

  private static expireOriginCookies(origin: string, domains: string[]): void {
    let rawCookies = '';
    try {
      rawCookies = webview.WebCookieManager.fetchCookieSync(origin);
    } catch (_err) {
      return;
    }
    if (rawCookies.length === 0) {
      return;
    }
    const pairs = rawCookies.split(';');
    const names: Set<string> = new Set<string>();
    for (let i = 0; i < pairs.length; i++) {
      const pair = pairs[i].trim();
      const eq = pair.indexOf('=');
      const name = eq >= 0 ? pair.slice(0, eq).trim() : pair;
      if (name.length > 0) {
        names.add(name);
      }
    }
    const parts = UrlPolicy.httpsComponents(origin);
    const host = parts !== null ? parts.host.toLowerCase() : '';
    names.forEach((name: string) => {
      SiteDataClearer.trySetExpired(origin, name, '');
      if (host.length > 0) {
        SiteDataClearer.trySetExpired(origin, name, host);
        SiteDataClearer.trySetExpired(origin, name, '.' + host);
      }
      for (let d = 0; d < domains.length; d++) {
        const dom = domains[d];
        if (host.length === 0 || LogoutSites.matches(host, [dom])) {
          SiteDataClearer.trySetExpired(origin, name, dom);
          SiteDataClearer.trySetExpired(origin, name, '.' + dom);
        }
      }
    });
  }

  private static trySetExpired(origin: string, name: string, domainAttr: string): void {
    const suffix = domainAttr.length > 0 ? '; Domain=' + domainAttr : '';
    const expiredBase = name + '=; Max-Age=0; Expires=Thu, 01 Jan 1970 00:00:00 GMT; Path=/' + suffix;
    try {
      webview.WebCookieManager.configCookieSync(origin, expiredBase);
      webview.WebCookieManager.configCookieSync(origin, expiredBase + '; Secure');
    } catch (_err) {
      // Ignore invalid domain attribute combinations
    }
  }
}
