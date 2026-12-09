package com.fairycrane.handycode;

import java.net.URI;
import java.net.URISyntaxException;
import java.util.Locale;

/** Official Taobao content and authentication hosts allowed inside WebView. */
public final class UrlPolicy {
    static final String LOCAL_LOGOUT_ACTION = "https://handycode.invalid/actions/logout";
    public static final String PDD_IDENTITY_APP_LINK = "pinduoduo://com.xunmeng.pinduoduo/mdkd/package?tab=ID_CODE";
    public static final String PDD_QR_SCAN_APP_LINK = "pinduoduo://com.xunmeng.pinduoduo/qr_scan.html?show_album_button=true";
    public static final String TAOBAO_ENTRY =
        "https://pages-fast.m.taobao.com/wow/z/uniapp/1011717/last-mile-fe/end-collect-platform/identity-code";
    public static final String TAOBAO_PARCELS_ENTRY =
        "https://pages-fast.m.taobao.com/wow/z/uniapp/1100333/last-mile-fe/m-end-school-tab/home";
    public static final String TAOBAO_ADD_PACKAGE_ENTRY =
        "https://pages-fast.m.taobao.com/wow/z/uniapp/1011717/last-mile-fe/end-collect-platform/school-search-ssr?from=XY&openFrom=emptyPackage";
    private static final String[] ALLOWED_HOSTS = {"taobao.com", "tmall.com", "alipay.com", "cainiao.com", "alibaba.com"};
    private UrlPolicy() {}

    public static boolean isAllowed(String raw) {
        URI uri = httpsUri(raw);
        if (uri == null) return false;
        String host = uri.getHost().toLowerCase(Locale.ROOT);
        for (String root : ALLOWED_HOSTS) {
            if (host.equals(root) || host.endsWith("." + root)) return true;
        }
        return false;
    }

    public static boolean isPddAllowed(String raw) {
        URI uri = httpsUri(raw);
        return uri != null && "m.pinduoduo.net".equalsIgnoreCase(uri.getHost());
    }

    public static boolean isTaobaoPhonePage(String raw) {
        URI uri = httpsUri(raw);
        return uri != null && "pages-fast.m.taobao.com".equalsIgnoreCase(uri.getHost()) && uri.getPath() != null
            && uri.getPath().matches("/wow/z/uniapp/1011717/last-mile-fe/end-collect-platform/phone-manage(?:-ssr|-xy-ssr)?");
    }

    public static boolean isTaobaoAddPhonePage(String raw) {
        URI uri = httpsUri(raw);
        return uri != null && "pages-fast.m.taobao.com".equalsIgnoreCase(uri.getHost()) && uri.getPath() != null
            && uri.getPath().matches("/wow/z/uniapp/1011717/last-mile-fe/end-collect-platform/add-friend-phone(?:-ssr)?");
    }

    public static boolean isTaobaoAddPackagePage(String raw) {
        URI uri = httpsUri(raw);
        return uri != null && "pages-fast.m.taobao.com".equalsIgnoreCase(uri.getHost()) && uri.getPath() != null
            && uri.getPath().matches("/wow/z/uniapp/1011717/last-mile-fe/end-collect-platform/school-search(?:-ssr)?");
    }

    public static boolean isPddLoginPage(String raw) {
        return isPddAllowed(raw) && "/login.html".equals(httpsUri(raw).getPath());
    }

    public static boolean isPddVerificationPage(String raw) {
        URI uri = httpsUri(raw);
        if (uri == null || !isPddAllowed(raw)) return false;
        String path = uri.getPath();
        return "/psnl_verification.html".equals(path)
            || "/login_verification.html".equals(path)
            || "/login_verification_owner.html".equals(path);
    }

    public static boolean isPddAuthPage(String raw) {
        return isPddLoginPage(raw) || isPddVerificationPage(raw);
    }

    public static boolean isPddHomeRedirect(String raw) {
        URI uri = httpsUri(raw);
        if (uri == null || !isPddAllowed(raw)) return false;
        String path = uri.getPath();
        return "/".equals(path) || "/index.html".equals(path);
    }

    public static String extractCookieValue(String cookieHeader, String name) {
        if (cookieHeader == null || cookieHeader.isEmpty() || name == null || name.isEmpty()) return "";
        String[] parts = cookieHeader.split(";");
        for (String part : parts) {
            int eq = part.indexOf('=');
            if (eq <= 0) continue;
            if (name.equals(part.substring(0, eq).trim())) {
                return part.substring(eq + 1).trim();
            }
        }
        return "";
    }

    public static boolean opensPddIdentity(String current, String target, boolean mainFrame, boolean gesture) {
        return mainFrame && gesture && isPddLoginPage(current) && PDD_IDENTITY_APP_LINK.equals(target);
    }

    public static boolean isPddAppBundle(String raw) {
        URI uri = httpsUri(raw);
        return uri != null && "pfile.pddpic.com".equalsIgnoreCase(uri.getHost())
            && uri.getPath() != null && uri.getPath().matches("/mdkd/mdkd/_next/static/chunks/pages/_app-[0-9a-f]+\\.js");
    }

    public static String pddRefreshPart(String raw) {
        URI uri = httpsUri(raw);
        if (uri == null || !"pfile.pddpic.com".equalsIgnoreCase(uri.getHost()) || uri.getPath() == null) return null;
        if (uri.getPath().matches("/mdkd/mdkd/_next/static/chunks/(?:1235|8173)-[0-9a-f]+\\.js")) return "identity";
        if (uri.getPath().matches("/mdkd/mdkd/_next/static/chunks/(?:8905|5709|5685)-[0-9a-f]+\\.js")) return "parcels";
        return null;
    }

    public static boolean isPddNumericChunk(String raw) {
        URI uri = httpsUri(raw);
        return uri != null && "pfile.pddpic.com".equalsIgnoreCase(uri.getHost()) && uri.getPath() != null
            && uri.getPath().matches("/mdkd/mdkd/_next/static/chunks/[0-9]+-[0-9a-f]+\\.js");
    }

    public static boolean isPddImmutableStaticAsset(String raw) {
        URI uri = httpsUri(raw);
        if (uri == null || !"pfile.pddpic.com".equalsIgnoreCase(uri.getHost()) || uri.getPath() == null) return false;
        String path = uri.getPath();
        if (path.contains("..") || isPddAppBundle(raw) || pddRefreshPart(raw) != null || isPddNumericChunk(raw)) return false;
        return path.matches("/mdkd/mdkd/_next/static/chunks/.+(?:[-.])[0-9a-f]+\\.js")
            || path.matches("/mdkd/mdkd/_next/static/css/(?:.+[-.])?[0-9a-f]+\\.css");
    }

    public static boolean isTaobaoIdentityEntry(String raw) {
        URI uri = httpsUri(raw);
        if (uri == null || !isAllowed(raw)) return false;
        String host = uri.getHost().toLowerCase(Locale.ROOT);
        if (!"pages-fast.m.taobao.com".equals(host) && !"pages.m.taobao.com".equals(host)) return false;
        String path = uri.getPath();
        if (path != null && path.endsWith("/") && path.length() > 1) {
            path = path.substring(0, path.length() - 1);
        }
        URI entry = httpsUri(TAOBAO_ENTRY);
        return entry != null && entry.getPath().equals(path);
    }

    public static boolean isTaobaoAuthUrl(String raw) {
        URI uri = httpsUri(raw);
        if (uri == null || !isAllowed(raw)) return false;
        String host = uri.getHost().toLowerCase(Locale.ROOT);
        if (host.startsWith("login.") || host.startsWith("passport.")
                || host.startsWith("aq.") || host.startsWith("sec.")) {
            return true;
        }
        String path = uri.getPath();
        return path != null && path.toLowerCase(Locale.ROOT)
            .matches(".*(?:^|/)(?:login|punish|verify|baxia)(?:[./_-].*)?");
    }

    private static URI httpsUri(String raw) {
        if (raw == null || raw.isEmpty() || raw.length() > 8192) return null;
        for (int i = 0; i < raw.length(); i++) {
            if (Character.isISOControl(raw.charAt(i)) || Character.isWhitespace(raw.charAt(i))
                    || raw.charAt(i) == '\\') return null;
        }
        try {
            URI uri = new URI(raw);
            if (!"https".equalsIgnoreCase(uri.getScheme()) || uri.getRawUserInfo() != null
                    || (uri.getPort() != -1 && uri.getPort() != 443)) return null;
            String host = uri.getHost();
            return host == null ? null : uri;
        } catch (URISyntaxException error) {
            return null;
        }
    }
}
