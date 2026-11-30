import { UrlPolicy } from './UrlPolicy';

export class JdUrlPolicy {
  static readonly ORDERS: string = 'https://trade.m.jd.com/order/orderlist_jdm.shtml';
  static readonly IDENTITY: string = 'https://convenient-h5.jd.com/identityCode?channel=xueshengjirukou';
  static readonly LOGIN: string =
    'https://plogin.m.jd.com/login/login?appid=100&returnurl=https%3A%2F%2Ftrade.m.jd.com%2Forder%2Forderlist_jdm.shtml';

  static isIdentity(raw: string | null | undefined): boolean {
    if (!JdUrlPolicy.allowed(raw)) {
      return false;
    }
    const parts = UrlPolicy.httpsComponents(raw);
    return parts !== null && parts.host.toLowerCase() === 'convenient-h5.jd.com' && parts.path === '/identityCode';
  }

  static isLoginHost(raw: string | null | undefined): boolean {
    const parts = UrlPolicy.httpsComponents(raw);
    return parts !== null && parts.host.toLowerCase() === 'plogin.m.jd.com';
  }

  static allowed(raw: string | null | undefined): boolean {
    const parts = UrlPolicy.httpsComponents(raw);
    if (parts === null) {
      return false;
    }
    const host = parts.host.toLowerCase();
    return host === 'jd.com' || host.endsWith('.jd.com');
  }

  static allowedImage(raw: string | null | undefined): boolean {
    if (raw === null || raw === undefined || raw.length > 500) {
      return false;
    }
    const parts = UrlPolicy.httpsComponents(raw);
    if (parts === null) {
      return false;
    }
    const host = parts.host.toLowerCase();
    return host === '360buyimg.com' || host.endsWith('.360buyimg.com') || host === 'jd.com' || host.endsWith('.jd.com');
  }
}
