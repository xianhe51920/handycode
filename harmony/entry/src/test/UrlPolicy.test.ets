import { describe, expect, it } from '@ohos/hypium';
import { JdUrlPolicy } from '../main/ets/common/JdUrlPolicy';
import { LogoutSites } from '../main/ets/common/LogoutSites';
import { UrlPolicy } from '../main/ets/common/UrlPolicy';

export default function urlPolicyTest(): void {
  describe('UrlPolicySuite', () => {
    it('allows_official_alibaba_ecosystem_https_hosts', 0, () => {
      const allowed: string[] = [
        UrlPolicy.TAOBAO_ENTRY,
        UrlPolicy.TAOBAO_PARCELS_ENTRY,
        UrlPolicy.CAINIAO_ENTRY,
        'https://login.m.taobao.com/login.htm',
        'https://login.taobao.com:443/',
        'HTTPS://LOGIN.TAOBAO.COM/',
        'https://memberprod.alipay.com/',
        'https://www.cainiao.com/',
        'https://login.alibaba.com/',
        'https://login.tmall.com/'
      ];
      for (let i = 0; i < allowed.length; i++) {
        expect(UrlPolicy.isAllowed(allowed[i])).assertTrue();
      }
    });

    it('rejects_disallowed_schemes_ports_userinfo_and_spoofed_hosts', 0, () => {
      const blocked: (string | null)[] = [
        null,
        '',
        'http://login.taobao.com/',
        'javascript:alert(1)',
        'file:///etc/passwd',
        'content://taobao.com/',
        'intent://taobao.com/',
        'taobao://m.taobao.com/',
        'https://taobao.com.evil.example/',
        'https://eviltaobao.com/',
        'https://taobao.com@evil.example/',
        'https://evil.example@taobao.com/',
        'https://login.taobao.com:444/',
        'https://taobao.com\\@evil.example/',
        'https://taobao.com./',
        'https://taobao.com%2eevil.example/',
        'https://taobao.com/\n',
        ' https://taobao.com/',
        'https:///taobao.com/',
        'https://login.taobao.com:0/',
        'https://pinduoduo.com/',
        'https://m.pinduoduo.net/mdkd/package?tab=ID_CODE'
      ];
      for (let i = 0; i < blocked.length; i++) {
        expect(UrlPolicy.isAllowed(blocked[i])).assertFalse();
      }
    });

    it('matches_taobao_identity_auth_and_popup_routes', 0, () => {
      const addPhone = UrlPolicy.TAOBAO_ENTRY.replace('identity-code', 'add-friend-phone-ssr');
      expect(UrlPolicy.isTaobaoAddPhonePage(addPhone + '?skeleton=true')).assertTrue();
      expect(UrlPolicy.isTaobaoAddPhonePage(UrlPolicy.TAOBAO_ENTRY)).assertFalse();
      expect(UrlPolicy.isTaobaoAddPackagePage(UrlPolicy.TAOBAO_ADD_PACKAGE_ENTRY)).assertTrue();

      expect(UrlPolicy.isTaobaoIdentityEntry(UrlPolicy.TAOBAO_ENTRY)).assertTrue();
      expect(UrlPolicy.isTaobaoIdentityEntry(UrlPolicy.TAOBAO_ENTRY + '/')).assertTrue();
      expect(UrlPolicy.isTaobaoIdentityEntry(UrlPolicy.TAOBAO_ENTRY + '?spm=test')).assertTrue();
      expect(
        UrlPolicy.isTaobaoIdentityEntry(
          UrlPolicy.TAOBAO_ENTRY.replace('pages-fast.m.taobao.com', 'pages.m.taobao.com')
        )
      ).assertTrue();
      expect(UrlPolicy.isTaobaoIdentityEntry(UrlPolicy.TAOBAO_PARCELS_ENTRY)).assertFalse();

      expect(UrlPolicy.isTaobaoAuthUrl('https://login.m.taobao.com/login.htm')).assertTrue();
      expect(UrlPolicy.isTaobaoAuthUrl('https://aq.taobao.com/durex/validate')).assertTrue();
      expect(UrlPolicy.isTaobaoAuthUrl('https://h5api.m.taobao.com/h5/mtop.test/1.0/_____tmd_____/punish')).assertTrue();
      expect(UrlPolicy.isTaobaoAuthUrl(UrlPolicy.TAOBAO_ENTRY)).assertFalse();
    });

    it('enforces_pdd_navigation_and_chunk_scopes', 0, () => {
      const login = 'https://m.pinduoduo.net/login.html?redirect=fixture';
      expect(UrlPolicy.opensPddIdentity(login, UrlPolicy.PDD_IDENTITY_APP_LINK, true, true)).assertTrue();
      expect(UrlPolicy.opensPddIdentity(login, UrlPolicy.PDD_IDENTITY_APP_LINK, false, true)).assertFalse();
      expect(UrlPolicy.opensPddIdentity(login, UrlPolicy.PDD_IDENTITY_APP_LINK, true, false)).assertFalse();
      expect(UrlPolicy.opensPddIdentity(UrlPolicy.PDD_ENTRY, UrlPolicy.PDD_IDENTITY_APP_LINK, true, true)).assertFalse();

      expect(UrlPolicy.isPddAllowed(UrlPolicy.PDD_ENTRY)).assertTrue();
      expect(UrlPolicy.isPddAllowed('https://m.pinduoduo.net:443/index.html')).assertTrue();
      expect(UrlPolicy.isPddAllowed('https://mobile.yangkeduo.com/')).assertFalse();

      expect(
        UrlPolicy.isPddAppBundle('https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/pages/_app-21fd7eb3eb3caac5.js')
      ).assertTrue();
      expect(
        UrlPolicy.pddRefreshPart('https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/8173-914a2baa3f71f059.js')
      ).assertEqual('identity');
      expect(
        UrlPolicy.pddRefreshPart('https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/5685-81ae63372e8a5082.js')
      ).assertEqual('parcels');
      expect(
        UrlPolicy.isPddNumericChunk('https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/9999-abc123.js')
      ).assertTrue();
      expect(
        UrlPolicy.isPddImmutableStaticAsset(
          'https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/framework-4556c45dd113b893.js'
        )
      ).assertTrue();
      expect(
        UrlPolicy.isPddImmutableStaticAsset(
          'https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/8173-914a2baa3f71f059.js'
        )
      ).assertFalse();
      expect(
        UrlPolicy.isPddImmutableStaticAsset(
          'https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/../secret-abc123.js'
        )
      ).assertFalse();
    });

    it('enforces_jd_policy_and_logout_site_isolation', 0, () => {
      expect(JdUrlPolicy.isIdentity(JdUrlPolicy.IDENTITY)).assertTrue();
      expect(JdUrlPolicy.isLoginHost(JdUrlPolicy.LOGIN)).assertTrue();
      expect(JdUrlPolicy.allowed(JdUrlPolicy.ORDERS)).assertTrue();
      expect(JdUrlPolicy.allowed('https://evil-jd.com/')).assertFalse();
      expect(JdUrlPolicy.allowedImage('https://img10.360buyimg.com/n1/jfs/t1/sample.jpg')).assertTrue();
      expect(JdUrlPolicy.allowedImage('http://img10.360buyimg.com/n1/jfs/t1/sample.jpg')).assertFalse();

      const tbDomains = LogoutSites.domains(1);
      const pddDomains = LogoutSites.domains(2);
      const jdDomains = LogoutSites.domains(3);

      expect(LogoutSites.matches('.m.taobao.com', tbDomains)).assertTrue();
      expect(LogoutSites.matches('page.cainiao.com', tbDomains)).assertTrue();
      expect(LogoutSites.matches('m.pinduoduo.net', tbDomains)).assertFalse();
      expect(LogoutSites.matches('trade.m.jd.com', tbDomains)).assertFalse();

      expect(LogoutSites.matches('m.pinduoduo.net', pddDomains)).assertTrue();
      expect(LogoutSites.matches('m.taobao.com', pddDomains)).assertFalse();

      expect(LogoutSites.matches('convenient-h5.jd.com', jdDomains)).assertTrue();
      expect(LogoutSites.matches('m.pinduoduo.net', jdDomains)).assertFalse();
    });
  });
}
