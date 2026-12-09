import com.fairycrane.handycode.UrlPolicy;

public final class PddUrlPolicyTest {
    private static int checked;
    private static void expect(boolean result, boolean actual) {
        checked++;
        if (result != actual) throw new AssertionError("PDD URL scope mismatch at case " + checked);
    }
    public static void main(String[] args) {
        String login = "https://m.pinduoduo.net/login.html?redirect=fixture";
        expect(true, UrlPolicy.PDD_QR_SCAN_APP_LINK.startsWith("pinduoduo://com.xunmeng.pinduoduo/"));
        expect(true, UrlPolicy.opensPddIdentity(login, UrlPolicy.PDD_IDENTITY_APP_LINK, true, true));
        expect(false, UrlPolicy.opensPddIdentity(login, UrlPolicy.PDD_IDENTITY_APP_LINK, false, true));
        expect(false, UrlPolicy.opensPddIdentity(login, UrlPolicy.PDD_IDENTITY_APP_LINK, true, false));
        for (String page : new String[]{null,"https://m.pinduoduo.net/mdkd/package?tab=ID_CODE","https://m.pinduoduo.net/psnl_verification.html","https://m.pinduoduo.net.evil.example/login.html","https://name@m.pinduoduo.net/login.html","http://m.pinduoduo.net/login.html"})
            expect(false, UrlPolicy.opensPddIdentity(page, UrlPolicy.PDD_IDENTITY_APP_LINK, true, true));
        for (String target : new String[]{null,"pinduoduo://com.xunmeng.pinduoduo/","intent://anything","https://mobile.yangkeduo.com/",UrlPolicy.PDD_IDENTITY_APP_LINK+"&unexpected=1","pinduoduo://other.package/mdkd/package?tab=ID_CODE"})
            expect(false, UrlPolicy.opensPddIdentity(login, target, true, true));
        for (String url : new String[]{"https://m.pinduoduo.net/mdkd/package?tab=ID_CODE", "https://m.pinduoduo.net/login.html", "https://m.pinduoduo.net/psnl_verification.html", "https://m.pinduoduo.net:443/index.html"})
            expect(true, UrlPolicy.isPddAllowed(url));
        for (String url : new String[]{null,"http://m.pinduoduo.net/","https://m.pinduoduo.net.evil.example/","https://name@m.pinduoduo.net/","https://m.pinduoduo.net:444/","https://api.pinduoduo.com/","https://mobile.yangkeduo.com/","pinduoduo://com.xunmeng.pinduoduo/"})
            expect(false, UrlPolicy.isPddAllowed(url));
        expect(true, UrlPolicy.isPddAppBundle("https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/pages/_app-21fd7eb3eb3caac5.js"));
        expect(true, "identity".equals(UrlPolicy.pddRefreshPart("https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/1235-91966cd87947ff3c.js")));
        expect(true, "identity".equals(UrlPolicy.pddRefreshPart("https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/8173-914a2baa3f71f059.js")));
        expect(true, "parcels".equals(UrlPolicy.pddRefreshPart("https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/8905-86d1ed3163cf59c9.js")));
        expect(true, "parcels".equals(UrlPolicy.pddRefreshPart("https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/5709-3b78309922cfea15.js")));
        expect(true, "parcels".equals(UrlPolicy.pddRefreshPart("https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/5685-81ae63372e8a5082.js")));
        expect(true, UrlPolicy.isPddNumericChunk("https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/9999-abc123.js"));
        expect(false, UrlPolicy.isPddNumericChunk("https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/framework-4556c45dd113b893.js"));
        for (String invalid : new String[]{"https://pfile.pddpic.com.evil.example/mdkd/mdkd/_next/static/chunks/1235-abc.js","https://name@pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/1235-abc.js","https://pfile.pddpic.com:444/mdkd/mdkd/_next/static/chunks/1235-abc.js","http://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/1235-abc.js","https://pfile.pddpic.com/other/1235-abc.js","https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/9999-abc.js","https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/8905-abc.js/extra"})
            expect(true, UrlPolicy.pddRefreshPart(invalid) == null);
        for (String url : new String[]{"https://pfile.pddpic.com.evil.example/mdkd/mdkd/_next/static/chunks/pages/_app-abc.js","http://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/pages/_app-abc.js","https://name@pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/pages/_app-abc.js","https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/pages/package-abc.js","https://pfile.pddpic.com/other/_app-abc.js","https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/pages/_app-abc.js/extra"})
            expect(false, UrlPolicy.isPddAppBundle(url));
        for (String url : new String[]{
                "https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/framework-4556c45dd113b893.js",
                "https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/pages/mdkd/package-abc123.js",
                "https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/commons.9f1e2d3c.js",
                "https://pfile.pddpic.com/mdkd/mdkd/_next/static/css/9f1e2d3c4b5a6789.css",
                "https://pfile.pddpic.com/mdkd/mdkd/_next/static/css/styles-9f1e2d3c.css"})
            expect(true, UrlPolicy.isPddImmutableStaticAsset(url));
        for (String url : new String[]{
                null,
                "https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/pages/_app-21fd7eb3eb3caac5.js",
                "https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/1235-91966cd87947ff3c.js",
                "https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/8173-914a2baa3f71f059.js",
                "https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/8905-86d1ed3163cf59c9.js",
                "https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/5709-3b78309922cfea15.js",
                "https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/5685-81ae63372e8a5082.js",
                "https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/9999-abc123.js",
                "https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/app.js",
                "https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/../secret-abc123.js",
                "https://pfile.pddpic.com.evil.example/mdkd/mdkd/_next/static/chunks/framework-abc123.js",
                "http://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/framework-abc123.js",
                "https://pfile.pddpic.com/mdkd/mdkd/_next/static/chunks/framework-abc123.js/extra"})
            expect(false, UrlPolicy.isPddImmutableStaticAsset(url));
        for (String url : new String[]{
                "https://m.pinduoduo.net/psnl_verification.html?VerifyAuthToken=abc&from=qr_code_login",
                "https://m.pinduoduo.net/login_verification.html",
                "https://m.pinduoduo.net/login_verification_owner.html"}) {
            expect(true, UrlPolicy.isPddVerificationPage(url));
            expect(true, UrlPolicy.isPddAuthPage(url));
        }
        expect(true, UrlPolicy.isPddAuthPage("https://m.pinduoduo.net/login.html"));
        for (String url : new String[]{
                null,
                "https://m.pinduoduo.net/mdkd/package?tab=ID_CODE",
                "https://m.pinduoduo.net.evil.example/psnl_verification.html",
                "http://m.pinduoduo.net/psnl_verification.html"}) {
            expect(false, UrlPolicy.isPddVerificationPage(url));
            expect(false, UrlPolicy.isPddAuthPage(url));
        }
        expect(true, UrlPolicy.isPddHomeRedirect("https://m.pinduoduo.net/"));
        expect(true, UrlPolicy.isPddHomeRedirect("https://m.pinduoduo.net/index.html?from=login"));
        expect(false, UrlPolicy.isPddHomeRedirect("https://m.pinduoduo.net/mdkd/package?tab=ID_CODE"));
        expect(false, UrlPolicy.isPddHomeRedirect("https://m.pinduoduo.net.evil.example/index.html"));
        expect(true, "tok_abc".equals(UrlPolicy.extractCookieValue("x=1; PDDAccessToken=tok_abc; y=2", "PDDAccessToken")));
        expect(true, "v2=eq".equals(UrlPolicy.extractCookieValue("FakePDDAccessToken=bad; PDDAccessToken=v2=eq", "PDDAccessToken")));
        expect(true, "".equals(UrlPolicy.extractCookieValue("FakePDDAccessToken=bad; PDDAccessToken=", "PDDAccessToken")));
        expect(true, "".equals(UrlPolicy.extractCookieValue(null, "PDDAccessToken")));
        System.out.println("PASS: " + checked + " PDD navigation / public-bundle scope cases");
    }
}
