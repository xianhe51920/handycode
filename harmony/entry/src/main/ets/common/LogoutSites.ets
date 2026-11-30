export class LogoutSites {
  static domains(page: number): string[] {
    if (page === 1) {
      return ['taobao.com', 'tmall.com', 'alipay.com', 'cainiao.com', 'alibaba.com'];
    }
    if (page === 2) {
      return ['pinduoduo.net'];
    }
    if (page === 3) {
      return ['jd.com'];
    }
    return [];
  }

  static seedOrigins(page: number): string[] {
    if (page === 1) {
      return [
        'https://taobao.com',
        'https://m.taobao.com',
        'https://pages-fast.m.taobao.com',
        'https://pages.m.taobao.com',
        'https://login.m.taobao.com',
        'https://login.taobao.com',
        'https://h5api.m.taobao.com',
        'https://acs.m.taobao.com',
        'https://tmall.com',
        'https://m.tmall.com',
        'https://alipay.com',
        'https://cainiao.com',
        'https://page.cainiao.com',
        'https://h5api.m.cainiao.com',
        'https://alibaba.com'
      ];
    }
    if (page === 2) {
      return [
        'https://pinduoduo.net',
        'https://m.pinduoduo.net'
      ];
    }
    if (page === 3) {
      return [
        'https://jd.com',
        'https://m.jd.com',
        'https://trade.m.jd.com',
        'https://convenient-h5.jd.com',
        'https://plogin.m.jd.com',
        'https://api.m.jd.com'
      ];
    }
    return [];
  }

  static matches(host: string, domains: string[]): boolean {
    let normalized = host.toLowerCase();
    while (normalized.startsWith('.')) {
      normalized = normalized.slice(1);
    }
    while (normalized.endsWith('.')) {
      normalized = normalized.slice(0, normalized.length - 1);
    }
    if (normalized.length === 0) {
      return false;
    }
    for (let i = 0; i < domains.length; i++) {
      const domain = domains[i];
      if (normalized === domain || normalized.endsWith('.' + domain)) {
        return true;
      }
    }
    return false;
  }
}
