package com.fairycrane.handycode;

import android.content.Context;
import android.content.res.AssetManager;
import android.net.http.SslError;
import android.view.View;
import android.webkit.CookieManager;
import android.webkit.SslErrorHandler;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceError;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.HashMap;
import java.util.Map;
import java.util.zip.GZIPInputStream;

/** Official H5 login and identity page, using its existing first-party proxy. */
final class PddPage extends LinearLayout {
    static final String ENTRY = "https://m.pinduoduo.net/mdkd/package?tab=ID_CODE";
    private WebView web;
    private final TextView status;
    private final LinearLayout actions;
    private final FrameLayout content;
    private final PickupLoadingView cover;
    private final Button retryBtn, clientBtn;
    private long navigation;
    private boolean packageNavigation;
    private boolean pageCommitted;
    private boolean coverFading;
    private Runnable presentationWatch;
    private float coverWidth, coverIdentity, coverParcels, coverHeading;
    private long coverStarted;
    private String compatibilityScript;
    private String phoneThemeScript;
    private String loginClientScript;
    private String qrVerifyScript;
    private final Runnable openClient;
    private final Runnable openScannerApp;
    private final Runnable requestLogout;
    private final java.util.function.Consumer<Boolean> sessionChanged;
    private final Map<String, byte[]> cachedAssets = new java.util.concurrent.ConcurrentHashMap<>();
    private final Object qrSaveLock = new Object();
    private final java.util.concurrent.atomic.AtomicBoolean qrSaveInFlight = new java.util.concurrent.atomic.AtomicBoolean(false);
    private boolean destroyed;
    private volatile boolean bundleAdjusted;
    private boolean sawLogin, returnedAfterLogin;
    private boolean layoutWorkflow;
    private boolean loginModalOpen;
    private long lastQrSaveTime;
    private android.net.Uri lastSavedQrUri;
    private String authBaselineToken;
    private final Runnable authCookieWatch = this::checkAuthCookieComplete;
    private boolean projectionActive;
    private boolean prewarming;
    private Runnable onSettled;
    private boolean dark;

    void setOnSettled(Runnable listener) {
        onSettled = listener;
    }

    private void notifySettled() {
        Runnable listener = onSettled;
        if (listener != null) listener.run();
    }

    void checkVisibleScanCode(android.webkit.ValueCallback<String> callback) {
        if (web == null || layoutWorkflow || cover.getVisibility() == View.VISIBLE || !pageCommitted) {
            callback.onReceiveValue("false");
            return;
        }
        web.evaluateJavascript(ScanCodeVisibility.SCRIPT, callback);
    }

    PddPage(Context context, Runnable openClient, Runnable openScannerApp, java.util.function.Consumer<Boolean> sessionChanged, Runnable requestLogout) {
        super(context);
        this.openClient = openClient;
        this.openScannerApp = openScannerApp;
        this.sessionChanged = sessionChanged;
        this.requestLogout = requestLogout;
        setOrientation(VERTICAL);
        dark = AppTheme.systemDefault(context) == AppTheme.MODE_DARK;
        setBackgroundColor(AppTheme.bg(dark));
        actions = new LinearLayout(context);
        actions.setPadding(dp(12), dp(4), dp(12), dp(4));
        actions.setGravity(android.view.Gravity.CENTER_VERTICAL);
        status = new TextView(context);
        status.setTextSize(12);
        status.setTextColor(0xff697386);
        status.setText("正在打开官方身份码网页…");
        actions.addView(status, new LinearLayout.LayoutParams(0, -2, 1));
        retryBtn = action("重试");
        retryBtn.setOnClickListener(view -> reload());
        actions.addView(retryBtn);
        clientBtn = action("打开客户端");
        clientBtn.setOnClickListener(view -> openClient.run());
        actions.addView(clientBtn);
        addView(actions);
        actions.setVisibility(View.GONE);
        content = new FrameLayout(context);
        content.setBackgroundColor(AppTheme.bg(dark));
        cover = new PickupLoadingView(context, true);
        cover.setDark(dark);
        content.addView(cover, new FrameLayout.LayoutParams(-1, -1));

        addView(content, new LinearLayout.LayoutParams(-1, 0, 1));
        setDark(dark);
        try {
            AssetManager assets = context.getAssets();
            phoneThemeScript = WebAssets.readText(assets, "phone-theme.js");
            compatibilityScript = WebAssets.readText(assets, "pdd-same-origin.js") + "\n"
                + WebAssets.readText(assets, "pdd-section-refresh.js") + "\n"
                + WebAssets.readText(assets, "pickup-motion.js") + "\n"
                + WebAssets.readText(assets, "pdd-layout.js");
            loginClientScript = WebAssets.readText(assets, "login-agreements.js") + "\n"
                + WebAssets.readText(assets, "pdd-login-client.js") + "\n"
                + WebAssets.readText(assets, "pdd-login-notice.js") + "\n"
                + WebAssets.readText(assets, "pdd-qr-login.js");
            qrVerifyScript = WebAssets.readText(assets, "pdd-qr-verify.js");
        } catch (java.io.IOException unavailable) {
            actions.setVisibility(View.VISIBLE);
            status.setText("无法读取网页兼容资源，请重新安装");
        }
    }

    void setDark(boolean value) {
        dark = value;
        setBackgroundColor(AppTheme.bg(dark));
        if (content != null) content.setBackgroundColor(AppTheme.bg(dark));
        actions.setBackgroundColor(AppTheme.surface(dark));
        status.setTextColor(AppTheme.muted(dark));
        retryBtn.setTextColor(AppTheme.accentText(dark));
        clientBtn.setTextColor(AppTheme.accentText(dark));
        cover.setDark(dark);
        if (web != null) {
            web.setBackgroundColor(AppTheme.bg(dark));
            syncDark(web);
        }
    }

    private void syncDark(WebView view) {
        if (view == null || destroyed) return;
        String script = "(function(d){"
            + "window.__HC_DARK__=d;"
            + "var root=document.documentElement;"
            + "var bg=d?'#0f1218':'#f5f6f8';"
            + "if(root){"
            + "root.setAttribute('data-hc-theme',d?'dark':'light');"
            + "root.style.setProperty('background',bg,'important');"
            + "root.style.setProperty('background-color',bg,'important');"
            + "root.style.setProperty('min-height','100vh','important');"
            + "}"
            + "if(document.body){"
            + "document.body.style.setProperty('background',bg,'important');"
            + "document.body.style.setProperty('background-color',bg,'important');"
            + "document.body.style.setProperty('min-height','100vh','important');"
            + "}"
            + "var st=document.getElementById('hc-pdd-early-theme');"
            + "if(!st&&(document.head||root)){"
            + "st=document.createElement('style');st.id='hc-pdd-early-theme';"
            + "(document.head||root).appendChild(st);"
            + "}"
            + "if(st){"
            + "st.textContent='html,body{min-height:100vh!important}'"
            + "+'html[data-hc-theme=\"dark\"],html[data-hc-theme=\"dark\"] body,html[data-hc-theme=\"dark\"] #main,html[data-hc-theme=\"dark\"] #login,html[data-hc-theme=\"dark\"] #login .main,html[data-hc-theme=\"dark\"] #login .container,html[data-hc-theme=\"dark\"] .qr-code-login-container,html[data-hc-theme=\"dark\"] .phone-bind-ui{background:#0f1218!important;background-color:#0f1218!important;color:#e6eaf2!important;color-scheme:dark}'"
            + "+'html[data-hc-theme=\"dark\"] #login .container .login-ui-form .login-input,html[data-hc-theme=\"dark\"] ._3W0iZ9uG,html[data-hc-theme=\"dark\"] .phone-bind-ui .back-btn,html[data-hc-theme=\"dark\"] #login .container .login-ui-form .submit-button-login,html[data-hc-theme=\"dark\"] #login .container .login-ui-form .login-input .input-group #code-button{background:#181c24!important;background-color:#181c24!important;color:#e6eaf2!important}'"
            + "+'html[data-hc-theme=\"dark\"] #login .container .login-ui-form .login-input .input-group input,html[data-hc-theme=\"dark\"] .phone-bind-ui input,html[data-hc-theme=\"dark\"] .OsyyMIcJ,html[data-hc-theme=\"dark\"] .qr-code-login-container .title,html[data-hc-theme=\"dark\"] .phone-bind-ui .verify-code .title{color:#e6eaf2!important;background:transparent!important}'"
            + "+'html[data-hc-theme=\"dark\"] ._1Z07n9Tg,html[data-hc-theme=\"dark\"] .agreement-wrap .link,html[data-hc-theme=\"dark\"] .qr-code-login-container .tip-line,html[data-hc-theme=\"dark\"] .phone-bind-ui .verify-code .desc{color:#9aa4b5!important}';"
            + "}"
            + "if(typeof window.HandyCodeSetDark==='function')window.HandyCodeSetDark(d);"
            + "})(" + dark + ");";
        if (phoneThemeScript != null) {
            script += phoneThemeScript + "\nHandyCodePhoneTheme.setDark(" + dark + ");";
        }
        view.evaluateJavascript(script, null);
    }

    private int dp(int value) { return (int)(value * getResources().getDisplayMetrics().density + 0.5f); }

    private Button action(String title) {
        Button button = new Button(getContext());
        button.setText(title);
        button.setTextSize(12);
        button.setAllCaps(false);
        button.setMinWidth(0);
        button.setMinimumWidth(0);
        return button;
    }

    private void showCover() {
        coverStarted = android.os.SystemClock.elapsedRealtime();
        stopPresentationWatch();
        coverFading = false;
        cover.animate().cancel();
        cover.setOpeningPhoneManagement(false);
        cover.resetGeometry();
        cover.setAlpha(1f);
        cover.setVisibility(View.VISIBLE);
        cover.invalidate();
    }

    private void revealPreparedPage(WebView view) {
        if (view == null || web != view || !pageCommitted || coverFading || cover.getVisibility() != View.VISIBLE) return;
        final long expected = navigation;
        view.postVisualStateCallback(expected, new WebView.VisualStateCallback() {
            @Override public void onComplete(long requestId) {
                if (destroyed || web != view || navigation != expected || coverFading || cover.getVisibility() != View.VISIBLE) return;
                coverFading = true;
                stopPresentationWatch();
                if (prewarming) {
                    cover.setAnimating(false);
                    cover.setVisibility(View.GONE);
                    cover.setAlpha(1f);
                    pausePage();
                    notifySettled();
                    return;
                }
                Runnable reveal = () -> {
                    if (destroyed || web != view || navigation != expected) return;
                    cover.animate().alpha(0f).setDuration(PickupLoadingView.FADE_DURATION).withEndAction(() -> {
                        if (!destroyed && navigation == expected) {
                            cover.setVisibility(View.GONE);
                            notifySettled();
                        }
                    }).start();
                };
                if (packageNavigation) cover.morphTo(coverWidth, coverIdentity, coverParcels, coverHeading, reveal);
                else reveal.run();
            }
        });
    }

    private void revealAssembledPage(WebView view) {
        if (view == null || web != view) return;
        syncDark(view);
        if (!pageCommitted || coverFading || cover.getVisibility() != View.VISIBLE) return;
        final long expected = navigation;
        view.evaluateJavascript("(function(){var s=document.getElementById('hc-pdd-shell'),a=document.getElementById('hc-pdd-identity'),b=document.getElementById('hc-pdd-parcels');if(!window.HandyPddLayout||!s||!a||!b||!document.querySelector('[data-hc-pdd-source]'))return null;var r=!!(a.dataset.ready&&b.dataset.ready);if(r&&window.HandyPickupMotion){HandyPickupMotion.cancel(a);HandyPickupMotion.cancel(b);}return {width:innerWidth,identity:a.getBoundingClientRect().height,parcels:b.getBoundingClientRect().height,heading:s.querySelector('.hc-pdd-heading').getBoundingClientRect().height,ready:r,settled:HandyPickupMotion.isSettled(a)&&HandyPickupMotion.isSettled(b)};})()", ready -> {
            if (destroyed || web != view || navigation != expected) return;
            try {
                org.json.JSONObject geometry = new org.json.JSONObject(ready);
                float expectedWidth = view.getWidth() / getResources().getDisplayMetrics().density;
                if (Math.abs(geometry.optDouble("width") - expectedWidth) > 1) return;
                if ((!geometry.optBoolean("ready") || !geometry.optBoolean("settled"))
                        && android.os.SystemClock.elapsedRealtime() - coverStarted < 12000) return;
                coverWidth = (float)geometry.getDouble("width");
                coverIdentity = (float)geometry.getDouble("identity");
                coverParcels = (float)geometry.getDouble("parcels");
                coverHeading = (float)geometry.getDouble("heading");
                revealPreparedPage(view);
            } catch (org.json.JSONException notReady) { /* Keep the opaque cover. */ }
        });
    }

    private boolean isPackageUrl(String url) {
        return UrlPolicy.isPddAllowed(url) && "/mdkd/package".equals(android.net.Uri.parse(url).getPath());
    }

    private void applyViewport(WebView view, boolean cards) {
        WebSettings settings = view.getSettings();
        boolean officialViewport = !cards;
        if (settings.getUseWideViewPort() != officialViewport) settings.setUseWideViewPort(officialViewport);
        if (settings.getLoadWithOverviewMode() != officialViewport) settings.setLoadWithOverviewMode(officialViewport);
    }

    private void stopPresentationWatch() {
        if (presentationWatch != null) removeCallbacks(presentationWatch);
        presentationWatch = null;
    }

    private void watchPresentation(final WebView view) {
        stopPresentationWatch();
        final long expected = navigation;
        presentationWatch = new Runnable() {
            private int attempts;
            @Override public void run() {
                if (presentationWatch != this) return;
                if (destroyed || web != view || navigation != expected || coverFading
                        || cover.getVisibility() != View.VISIBLE || attempts++ >= 200) {
                    stopPresentationWatch(); return;
                }
                if (isPackageUrl(view.getUrl())) { packageNavigation = true; revealAssembledPage(view); }
                else if (UrlPolicy.isPddAllowed(view.getUrl())) revealPreparedPage(view);
                if (presentationWatch == this) postDelayed(this, 100);
            }
        };
        postDelayed(presentationWatch, 80);
    }

    void showPage() {
        if (destroyed || compatibilityScript == null) return;
        prewarming = false;
        cover.setAnimating(cover.getVisibility() == View.VISIBLE);
        setProjectionActive(true);
        if (web != null) {
            web.onResume();
            syncDark(web);
            if (UrlPolicy.isPddAuthPage(web.getUrl())) scheduleAuthCookieWatch();
            return;
        }
        ensureWeb();
    }

    void prewarmPage() {
        if (destroyed || compatibilityScript == null || web != null) return;
        prewarming = true;
        cover.setAnimating(false);
        setProjectionActive(true);
        ensureWeb();
    }

    private void ensureWeb() {
        if (web != null) return;
        web = new WebView(getContext());
        web.setBackgroundColor(AppTheme.bg(dark));
        web.setOverScrollMode(View.OVER_SCROLL_NEVER);
        WebSettings settings = web.getSettings();
        settings.setJavaScriptEnabled(true);
        settings.setDomStorageEnabled(true);
        settings.setTextZoom(100);
        settings.setAllowFileAccess(false);
        settings.setAllowContentAccess(false);
        settings.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
        settings.setSafeBrowsingEnabled(true);
        settings.setUseWideViewPort(true);
        settings.setLoadWithOverviewMode(true);
        CookieManager.getInstance().setAcceptCookie(true);
        CookieManager.getInstance().setAcceptThirdPartyCookies(web, false);
        web.setWebViewClient(new WebViewClient() {
            @Override public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
                if (UrlPolicy.LOCAL_LOGOUT_ACTION.equals(request.getUrl().toString())) {
                    if (request.isForMainFrame() && request.hasGesture() && isPackageUrl(view.getUrl()) && !layoutWorkflow) {
                        view.post(() -> { if (view == web && isPackageUrl(view.getUrl()) && !layoutWorkflow) requestLogout.run(); });
                    }
                    return true;
                }
                if (UrlPolicy.opensPddIdentity(view.getUrl(), request.getUrl().toString(), request.isForMainFrame(), request.hasGesture())) {
                    openClient.run();
                    return true;
                }
                if (!request.isForMainFrame() || UrlPolicy.isPddAllowed(request.getUrl().toString())) return false;
                status.setText("网页请求打开其他地址，请使用官方登录页");
                return true;
            }
            @Override public boolean shouldOverrideUrlLoading(WebView view, String url) {
                if (UrlPolicy.LOCAL_LOGOUT_ACTION.equals(url)) return true;
                if (UrlPolicy.isPddAllowed(url)) return false;
                status.setText("网页请求打开其他地址，请使用官方登录页");
                return true;
            }
            @Override public WebResourceResponse shouldInterceptRequest(WebView view, WebResourceRequest request) {
                String url = request.getUrl().toString();
                boolean appBundle = UrlPolicy.isPddAppBundle(url);
                boolean numericChunk = !appBundle && UrlPolicy.isPddNumericChunk(url);
                boolean immutableAsset = !appBundle && !numericChunk && UrlPolicy.isPddImmutableStaticAsset(url);
                if (!"GET".equals(request.getMethod()) || (!appBundle && !numericChunk && !immutableAsset)) return null;
                BundleResult result = loadBundle(url, appBundle, numericChunk);
                if (result == null) {
                    if (appBundle) post(() -> { if (!destroyed) { actions.setVisibility(View.VISIBLE); status.setText("网页兼容加载失败，请点重试"); } });
                    return null;
                }
                if (appBundle) bundleAdjusted = true;
                Map<String, String> headers = new HashMap<>();
                headers.put("Cache-Control", result.immutable ? "public, max-age=31536000, immutable" : "no-store");
                headers.put("Access-Control-Allow-Origin", "https://m.pinduoduo.net");
                InputStream stream = new ByteArrayInputStream(result.bytes);
                if (appBundle) {
                    byte[] prefix = ("window.__HC_DARK__=" + dark + ";\n").getBytes(StandardCharsets.UTF_8);
                    stream = new java.io.SequenceInputStream(new ByteArrayInputStream(prefix), stream);
                }
                String mime = immutableAsset && isCssAsset(url) ? "text/css" : "application/javascript";
                return new WebResourceResponse(mime, "UTF-8", 200, "OK", headers, stream);
            }
            @Override public void onPageStarted(WebView view, String url, android.graphics.Bitmap icon) {
                final long expected = ++navigation;
                pageCommitted = false;
                boolean login = UrlPolicy.isPddLoginPage(url);
                if (login) sessionChanged.accept(false);
                showCover();
                if (UrlPolicy.isPddHomeRedirect(url)) {
                    authBaselineToken = null;
                    stopAuthCookieWatch();
                    layoutWorkflow = false;
                    loginModalOpen = false;
                    actions.setVisibility(View.GONE);
                    view.stopLoading();
                    view.post(() -> { if (!destroyed && web == view) view.loadUrl(ENTRY); });
                    return;
                }
                if (UrlPolicy.isPddAllowed(url) && "/mdkd/cellPhoneList".equals(android.net.Uri.parse(url).getPath())) {
                    cover.setOpeningPhoneManagement(true);
                }
                layoutWorkflow = false;
                loginModalOpen = false;
                boolean packagePage = isPackageUrl(url);
                applyViewport(view, packagePage);
                packageNavigation = packagePage;
                actions.setVisibility(View.GONE);
                if (packagePage) {
                    authBaselineToken = null;
                    stopAuthCookieWatch();
                    postDelayed(() -> {
                        if (!destroyed && navigation == expected && cover.getVisibility() == View.VISIBLE && cover.getAlpha() == 1f) {
                            actions.setVisibility(View.VISIBLE);
                            status.setText("页面暂未就绪，请点重试");
                        }
                    }, 18000);
                }
                if (!UrlPolicy.isPddAllowed(url)) {
                    stopAuthCookieWatch();
                    view.stopLoading();
                    status.setText("请留在拼多多官方网页完成登录");
                } else {
                    boolean identity = android.net.Uri.parse(url).getPath().startsWith("/mdkd/");
                    if (login) {
                        sawLogin = true;
                        returnedAfterLogin = false;
                        authBaselineToken = readPddAccessToken();
                        scheduleAuthCookieWatch();
                    } else if (UrlPolicy.isPddVerificationPage(url)) {
                        sawLogin = true;
                        returnedAfterLogin = false;
                        if (authBaselineToken == null) authBaselineToken = readPddAccessToken();
                        scheduleAuthCookieWatch();
                    }
                    status.setText(identity ? "正在加载官方身份码…" : "请在官方网页完成登录或验证");
                }
            }
            @Override public void onPageCommitVisible(WebView view, String url) {
                if (destroyed || web != view || !UrlPolicy.isPddAllowed(url)) return;
                pageCommitted = true;
                packageNavigation = isPackageUrl(url);
                prepareLoginClientButton(view, url);
                syncDark(view);
                if (packageNavigation) revealAssembledPage(view);
                else if (UrlPolicy.isPddAllowed(url)) revealPreparedPage(view);
                watchPresentation(view);
            }
            @Override public void onPageFinished(WebView view, String url) {
                if (destroyed || web != view || !UrlPolicy.isPddAllowed(url) || !url.equals(view.getUrl())) return;
                CookieManager.getInstance().flush();
                prepareLoginClientButton(view, url);
                syncDark(view);
                if (UrlPolicy.isPddHomeRedirect(url)) {
                    returnedAfterLogin = true;
                    view.post(() -> { if (!destroyed && web == view) view.loadUrl(ENTRY); });
                    return;
                }
                pageCommitted = true;
                packageNavigation = isPackageUrl(url);
                if (packageNavigation) revealAssembledPage(view);
                else revealPreparedPage(view);
                watchPresentation(view);
                if (UrlPolicy.isPddAllowed(url) && android.net.Uri.parse(url).getPath().startsWith("/mdkd/")) {
                    status.setText(bundleAdjusted ? "官方身份码网页" : "网页兼容未确认，请点重试");
                }
            }
            @Override public void onReceivedError(WebView view, WebResourceRequest request, WebResourceError error) {
                if (request.isForMainFrame()) {
                    actions.setVisibility(View.VISIBLE);
                    status.setText("网页未打开，请检查网络后重试");
                    if (prewarming) pausePage();
                    notifySettled();
                }
            }
            @Override public void onReceivedHttpError(WebView view, WebResourceRequest request, WebResourceResponse response) {
                if (request.isForMainFrame()) {
                    actions.setVisibility(View.VISIBLE);
                    status.setText("官方网页暂时不可用，请稍后重试");
                    if (prewarming) pausePage();
                    notifySettled();
                }
            }
            @Override public void onReceivedSslError(WebView view, SslErrorHandler handler, SslError error) {
                handler.cancel();
                actions.setVisibility(View.VISIBLE);
                status.setText("安全连接验证失败，请检查网络或手机日期");
                if (prewarming) pausePage();
                notifySettled();
            }
            @Override public boolean onRenderProcessGone(WebView view, android.webkit.RenderProcessGoneDetail detail) {
                if (web == view) {
                    content.removeView(view);
                    view.destroy();
                    web = null;
                    showCover();
                    actions.setVisibility(View.VISIBLE);
                    status.setText("网页组件已停止，请点重试");
                }
                return true;
            }
        });
        web.setWebChromeClient(new WebChromeClient() {
            @Override public boolean onConsoleMessage(android.webkit.ConsoleMessage message) {
                String value = message.message();
                if (value != null && value.startsWith("__HANDYCODE_PDD_GEOCODE__:")) {
                    resolveStationCoords(value.substring("__HANDYCODE_PDD_GEOCODE__:".length()));
                    return true;
                }
                if (web != null && UrlPolicy.isPddLoginPage(web.getUrl()) && value != null) {
                    if (value.startsWith("__HANDYCODE_PDD_LOGIN_MODAL__:")) {
                        loginModalOpen = "open".equals(value.substring("__HANDYCODE_PDD_LOGIN_MODAL__:".length()));
                        return true;
                    }
                    if (value.startsWith("__HANDYCODE_PDD_QR_SAVE_OPEN__:")) {
                        long now = android.os.SystemClock.elapsedRealtime();
                        if (now - lastQrSaveTime >= 1200) {
                            lastQrSaveTime = now;
                            saveQrAndOpenPdd(value.substring("__HANDYCODE_PDD_QR_SAVE_OPEN__:".length()));
                        }
                        return true;
                    }
                }
                if (web != null && isPackageUrl(web.getUrl()) && "__HANDYCODE_PDD_AUTH__:signed-in".equals(value)) {
                    sessionChanged.accept(true);
                    return true;
                }
                if (value == null || !value.startsWith("__HANDYCODE_PDD_LAYOUT__:")) return false;
                if (web == null || !isPackageUrl(web.getUrl())) return true;
                packageNavigation = true;
                syncDark(web);
                String phase = value.substring("__HANDYCODE_PDD_LAYOUT__:".length());
                layoutWorkflow = "source".equals(phase);
                applyViewport(web, !layoutWorkflow);
                if ("loading".equals(phase) && !projectionActive) applyProjectionActive();
                if ("loading".equals(phase) || "cards".equals(phase) || layoutWorkflow) {
                    actions.setVisibility(View.GONE);
                    if (cover.getVisibility() == View.VISIBLE) revealAssembledPage(web);
                }
                else if ("unavailable".equals(phase)) {
                    actions.setVisibility(View.VISIBLE);
                    status.setText("暂未整理官方内容，请点重试");
                }
                return true;
            }
            @Override public void onPermissionRequest(android.webkit.PermissionRequest request) { request.deny(); }
        });
        content.addView(web, 0, new FrameLayout.LayoutParams(-1, -1));
        web.loadUrl(ENTRY);
    }

    private String readPddAccessToken() {
        return UrlPolicy.extractCookieValue(
            CookieManager.getInstance().getCookie("https://m.pinduoduo.net"),
            "PDDAccessToken");
    }

    private void scheduleAuthCookieWatch() {
        removeCallbacks(authCookieWatch);
        if (!destroyed && !prewarming && web != null && UrlPolicy.isPddAuthPage(web.getUrl())) {
            postDelayed(authCookieWatch, 350);
        }
    }

    private void stopAuthCookieWatch() {
        removeCallbacks(authCookieWatch);
    }

    private void checkAuthCookieComplete() {
        removeCallbacks(authCookieWatch);
        if (destroyed || prewarming || web == null || !UrlPolicy.isPddAuthPage(web.getUrl())) return;
        String current = readPddAccessToken();
        if (!current.isEmpty() && authBaselineToken != null && !current.equals(authBaselineToken)) {
            authBaselineToken = null;
            CookieManager.getInstance().flush();
            web.loadUrl(ENTRY);
            return;
        }
        scheduleAuthCookieWatch();
    }

    private void prepareLoginClientButton(WebView view, String url) {
        if (web != view) return;
        if (loginClientScript != null && UrlPolicy.isPddLoginPage(url)) {
            view.evaluateJavascript(loginClientScript, null);
        } else if (qrVerifyScript != null && UrlPolicy.isPddVerificationPage(url)) {
            view.evaluateJavascript(qrVerifyScript, null);
        }
    }

    private void resolveStationCoords(String payload) {
        if (payload == null || destroyed) return;
        String[] parts = payload.split("\t", 3);
        if (parts.length < 1 || parts[0].isEmpty()) return;
        final String code = parts[0];
        final String detail = parts.length > 1 ? parts[1] : "";
        final String name = parts.length > 2 ? parts[2] : "";
        final Context appContext = getContext().getApplicationContext();
        Thread t = new Thread(() -> {
            double lng = 0;
            double lat = 0;
            try {
                if (android.location.Geocoder.isPresent()) {
                    android.location.Geocoder geocoder = new android.location.Geocoder(appContext, java.util.Locale.CHINA);
                    String[] queries = new String[] {
                        name.trim(),
                        (name + " " + detail).trim(),
                        (detail + " " + name).trim(),
                        detail.trim()
                    };
                    for (String q : queries) {
                        if (q.isEmpty()) continue;
                        java.util.List<android.location.Address> list = geocoder.getFromLocationName(q, 1);
                        if (list != null && !list.isEmpty()) {
                            android.location.Address addr = list.get(0);
                            if (addr != null && addr.hasLatitude() && addr.hasLongitude()) {
                                lat = addr.getLatitude();
                                lng = addr.getLongitude();
                                break;
                            }
                        }
                    }
                }
            } catch (Exception ignored) {}
            final double finalLng = lng;
            final double finalLat = lat;
            post(() -> {
                if (destroyed || web == null) return;
                String js = "window.__hcOnStationCoords&&window.__hcOnStationCoords("
                    + org.json.JSONObject.quote(code) + "," + finalLng + "," + finalLat + ")";
                web.evaluateJavascript(js, null);
            });
        }, "hc-pdd-geocode");
        t.setDaemon(true);
        t.start();
    }

    private void saveQrAndOpenPdd(String base64Png) {
        if (destroyed || base64Png == null || base64Png.length() < 64 || base64Png.length() > 512000) return;
        if (!qrSaveInFlight.compareAndSet(false, true)) return;
        final Context appContext = getContext().getApplicationContext();
        Thread t = new Thread(() -> {
            android.graphics.Bitmap decoded = null;
            android.graphics.Bitmap framed = null;
            String errorToast = null;
            boolean saved = false;
            try {
                byte[] raw = android.util.Base64.decode(base64Png, android.util.Base64.DEFAULT);
                decoded = android.graphics.BitmapFactory.decodeByteArray(raw, 0, raw.length);
                if (decoded == null || decoded.getWidth() < 64 || decoded.getHeight() < 64
                        || decoded.getWidth() > 2048 || decoded.getHeight() > 2048) {
                    errorToast = "二维码尚未准备好，请稍后重试";
                } else {
                    framed = android.graphics.Bitmap.createBitmap(640, 640, android.graphics.Bitmap.Config.ARGB_8888);
                    android.graphics.Canvas canvas = new android.graphics.Canvas(framed);
                    canvas.drawColor(android.graphics.Color.WHITE);
                    android.graphics.Paint paint = new android.graphics.Paint();
                    paint.setFilterBitmap(false);
                    canvas.drawBitmap(decoded, null, new android.graphics.Rect(64, 64, 576, 576), paint);

                    android.content.ContentResolver resolver = appContext.getContentResolver();
                    android.net.Uri newUri = null;
                    synchronized (qrSaveLock) {
                        if (lastSavedQrUri != null) {
                            try { resolver.delete(lastSavedQrUri, null, null); } catch (Exception ignored) {}
                            lastSavedQrUri = null;
                        }
                        android.content.ContentValues values = new android.content.ContentValues();
                        values.put(android.provider.MediaStore.Images.Media.DISPLAY_NAME,
                            "handycode_pdd_qr_" + System.currentTimeMillis() + ".png");
                        values.put(android.provider.MediaStore.Images.Media.MIME_TYPE, "image/png");
                        if (android.os.Build.VERSION.SDK_INT >= 29) {
                            values.put(android.provider.MediaStore.Images.Media.RELATIVE_PATH,
                                android.os.Environment.DIRECTORY_PICTURES + "/HandyCode");
                            values.put(android.provider.MediaStore.Images.Media.IS_PENDING, 1);
                        }
                        newUri = resolver.insert(android.provider.MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values);
                        if (newUri == null) {
                            errorToast = "无法保存到相册，请先截图再用拼多多扫码";
                        } else {
                            try (java.io.OutputStream out = resolver.openOutputStream(newUri)) {
                                if (out == null || !framed.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, out)) {
                                    throw new java.io.IOException("compress failed");
                                }
                                out.flush();
                            } catch (Exception writeErr) {
                                try { resolver.delete(newUri, null, null); } catch (Exception ignored) {}
                                throw writeErr;
                            }
                            if (android.os.Build.VERSION.SDK_INT >= 29) {
                                android.content.ContentValues done = new android.content.ContentValues();
                                done.put(android.provider.MediaStore.Images.Media.IS_PENDING, 0);
                                resolver.update(newUri, done, null, null);
                            }
                            lastSavedQrUri = newUri;
                            saved = true;
                        }
                    }
                }
            } catch (SecurityException permissionDenied) {
                errorToast = "缺少相册写入权限，请直接截图再用拼多多扫码";
            } catch (Exception failed) {
                if (errorToast == null) errorToast = "二维码保存失败，请直接截图再用拼多多扫码";
            } finally {
                if (decoded != null) decoded.recycle();
                if (framed != null) framed.recycle();
            }
            final boolean ok = saved;
            final String message = errorToast;
            if (!post(() -> {
                qrSaveInFlight.set(false);
                if (destroyed) return;
                if (ok) {
                    openScannerApp.run();
                } else if (message != null) {
                    android.widget.Toast.makeText(appContext, message, android.widget.Toast.LENGTH_LONG).show();
                }
            })) {
                qrSaveInFlight.set(false);
            }
        }, "hc-pdd-qr-save");
        try {
            t.setDaemon(true);
            t.start();
        } catch (Throwable startError) {
            qrSaveInFlight.set(false);
        }
    }

    private static final class BundleResult {
        final byte[] bytes;
        final boolean immutable;
        BundleResult(byte[] bytes, boolean immutable) {
            this.bytes = bytes;
            this.immutable = immutable;
        }
    }

    private static boolean isCssAsset(String raw) {
        String path = android.net.Uri.parse(raw).getPath();
        return path != null && path.endsWith(".css");
    }

    private java.io.File bundleCacheFile(String cacheKey, String ext) {
        try {
            java.io.File dir = new java.io.File(getContext().getCacheDir(), "pdd_bundles_v3");
            if (!dir.exists() && !dir.mkdirs()) return null;
            java.security.MessageDigest digest = java.security.MessageDigest.getInstance("SHA-256");
            byte[] hash = digest.digest(cacheKey.getBytes(StandardCharsets.UTF_8));
            StringBuilder hex = new StringBuilder(64);
            for (byte b : hash) hex.append(String.format(java.util.Locale.ROOT, "%02x", b));
            return new java.io.File(dir, hex + ext);
        } catch (Exception ignored) {
            return null;
        }
    }

    private byte[] readDiskBundle(String cacheKey, String ext) {
        java.io.File file = bundleCacheFile(cacheKey, ext);
        if (file == null || !file.isFile() || file.length() <= 0 || file.length() > 6 * 1024 * 1024) return null;
        try (java.io.FileInputStream in = new java.io.FileInputStream(file);
             ByteArrayOutputStream out = new ByteArrayOutputStream((int) file.length())) {
            byte[] buf = new byte[8192];
            int n;
            while ((n = in.read(buf)) != -1) out.write(buf, 0, n);
            return out.toByteArray();
        } catch (java.io.IOException ignored) {
            return null;
        }
    }

    private void writeDiskBundle(String cacheKey, String ext, byte[] bytes) {
        java.io.File file = bundleCacheFile(cacheKey, ext);
        if (file == null || bytes == null || bytes.length == 0) return;
        try {
            java.io.File dir = file.getParentFile();
            if (dir != null) {
                java.io.File[] existing = dir.listFiles();
                if (existing != null && existing.length >= 64) {
                    for (java.io.File f : existing) f.delete();
                }
            }
            java.io.File tmp = new java.io.File(file.getParentFile(), file.getName() + ".tmp");
            try (java.io.FileOutputStream out = new java.io.FileOutputStream(tmp)) {
                out.write(bytes);
            }
            if (!tmp.renameTo(file)) tmp.delete();
        } catch (Exception ignored) {}
    }

    private void putMemoryCache(String key, byte[] bytes) {
        if (cachedAssets.size() >= 32) cachedAssets.clear();
        cachedAssets.put(key, bytes);
    }

    private BundleResult loadBundle(String address, boolean appBundle, boolean numericChunk) {
        String ext = !appBundle && !numericChunk && isCssAsset(address) ? ".css" : ".js";
        if (appBundle) {
            String key = "app|" + (compatibilityScript == null ? 0 : compatibilityScript.hashCode()) + "|" + address;
            byte[] cached = cachedAssets.get(key);
            if (cached == null) cached = readDiskBundle(key, ext);
            if (cached != null) {
                putMemoryCache(key, cached);
                return new BundleResult(cached, false);
            }
        } else if (numericChunk) {
            String patchedKey = "patched|" + PddBundleAdapter.VERSION + "|" + address;
            byte[] patchedCached = cachedAssets.get(patchedKey);
            if (patchedCached == null) patchedCached = readDiskBundle(patchedKey, ext);
            if (patchedCached != null) {
                putMemoryCache(patchedKey, patchedCached);
                return new BundleResult(patchedCached, false);
            }
            String rawKey = "raw|" + address;
            byte[] rawCached = cachedAssets.get(rawKey);
            if (rawCached == null) rawCached = readDiskBundle(rawKey, ext);
            if (rawCached != null) {
                putMemoryCache(rawKey, rawCached);
                return new BundleResult(rawCached, true);
            }
        } else {
            String rawKey = "raw|" + address;
            byte[] cached = cachedAssets.get(rawKey);
            if (cached == null) cached = readDiskBundle(rawKey, ext);
            if (cached != null) {
                putMemoryCache(rawKey, cached);
                return new BundleResult(cached, true);
            }
        }

        HttpURLConnection connection = null;
        try {
            connection = (HttpURLConnection)new URL(address).openConnection();
            connection.setConnectTimeout(10000);
            connection.setReadTimeout(12000);
            connection.setInstanceFollowRedirects(false);
            connection.setRequestProperty("Accept-Encoding", "gzip");
            if (connection.getResponseCode() != 200) return null;
            String type = connection.getContentType();
            boolean expectCss = ".css".equals(ext);
            if (type == null || (expectCss ? !type.contains("css") : !(type.contains("javascript") || type.contains("ecmascript")))) return null;
            InputStream raw = connection.getInputStream();
            if ("gzip".equalsIgnoreCase(connection.getContentEncoding())) raw = new GZIPInputStream(raw);
            try (InputStream input = raw; ByteArrayOutputStream output = new ByteArrayOutputStream()) {
                byte[] buffer = new byte[8192];
                int count;
                while ((count = input.read(buffer)) != -1) {
                    if (output.size() + count > 6 * 1024 * 1024) return null;
                    output.write(buffer, 0, count);
                }
                byte[] bytes = output.toByteArray();
                if (appBundle) {
                    String key = "app|" + (compatibilityScript == null ? 0 : compatibilityScript.hashCode()) + "|" + address;
                    output.reset();
                    output.write(compatibilityScript.getBytes(StandardCharsets.UTF_8));
                    output.write('\n');
                    output.write(bytes);
                    bytes = output.toByteArray();
                    putMemoryCache(key, bytes);
                    writeDiskBundle(key, ext, bytes);
                    return new BundleResult(bytes, false);
                }
                if (numericChunk) {
                    String source = new String(bytes, StandardCharsets.UTF_8);
                    String patchedSource = PddBundleAdapter.patchNumericChunk(source);
                    if (patchedSource != null) {
                        byte[] patchedBytes = patchedSource.getBytes(StandardCharsets.UTF_8);
                        String patchedKey = "patched|" + PddBundleAdapter.VERSION + "|" + address;
                        putMemoryCache(patchedKey, patchedBytes);
                        writeDiskBundle(patchedKey, ext, patchedBytes);
                        return new BundleResult(patchedBytes, false);
                    }
                    if (UrlPolicy.pddRefreshPart(address) != null) return null;
                }
                String rawKey = "raw|" + address;
                putMemoryCache(rawKey, bytes);
                writeDiskBundle(rawKey, ext, bytes);
                return new BundleResult(bytes, true);
            }
        } catch (java.io.IOException unavailable) {
            return null;
        } finally {
            if (connection != null) connection.disconnect();
        }
    }

    private void reload() {
        sawLogin = false;
        returnedAfterLogin = false;
        bundleAdjusted = false;
        authBaselineToken = null;
        stopAuthCookieWatch();
        if (web == null) showPage();
        else web.loadUrl(ENTRY);
    }

    boolean goBack() {
        if (layoutWorkflow && web != null) {
            web.evaluateJavascript("window.HandyPddLayout&&window.HandyPddLayout.back()", null);
            return true;
        }
        if (loginModalOpen && web != null && UrlPolicy.isPddLoginPage(web.getUrl())) {
            loginModalOpen = false;
            web.evaluateJavascript("window.HandyPddQrLogin&&window.HandyPddQrLogin.back()", null);
            return true;
        }
        if (web == null || !web.canGoBack()) return false;
        web.goBack();
        return true;
    }

    void scrollFocusedInput() {
        if (web != null) web.evaluateJavascript("(function(){var e=document.activeElement;if(e&&e.matches('input,textarea'))e.scrollIntoView({block:'center'});})()", null);
    }

    private void setProjectionActive(boolean active) {
        if (projectionActive == active) return;
        projectionActive = active;
        applyProjectionActive();
    }

    private void applyProjectionActive() {
        if (web != null && isPackageUrl(web.getUrl())) {
            web.evaluateJavascript("window.HandyPddLayout && window.HandyPddLayout.setActive("
                + projectionActive + ")", null);
        }
    }

    // Stop rebuilding cards on tab switches, while retaining the live WebView
    // and its compositor for an immediate, populated swipe preview.
    void idlePage() { prewarming = false; cover.setAnimating(false); setProjectionActive(false); }
    void pausePage() { idlePage(); stopAuthCookieWatch(); if (web != null) web.onPause(); }
    void resumePage(boolean active) {
        if (active) prewarming = false;
        cover.setAnimating(active && cover.getVisibility() == View.VISIBLE);
        if (web != null) {
            web.onResume();
            if (active && UrlPolicy.isPddLoginPage(web.getUrl())) {
                web.evaluateJavascript("window.HandyPddQrLogin&&window.HandyPddQrLogin.onResume()", null);
            }
            if (active && UrlPolicy.isPddAuthPage(web.getUrl())) scheduleAuthCookieWatch();
        }
        setProjectionActive(active);
    }
    void resetSessionView() {
        navigation++;
        stopAuthCookieWatch();
        authBaselineToken = null;
        sessionChanged.accept(false);
        if (web != null) {
            web.stopLoading();
            web.setWebChromeClient(null);
            web.setWebViewClient(new WebViewClient());
            content.removeView(web);
            web.destroy();
            web = null;
        }
        pageCommitted = packageNavigation = layoutWorkflow = loginModalOpen = false;
        sawLogin = returnedAfterLogin = bundleAdjusted = false;
        actions.setVisibility(View.GONE);
        showCover();
        idlePage();
    }
    void destroyPage() {
        destroyed = true;
        stopPresentationWatch();
        stopAuthCookieWatch();
        cover.setAnimating(false);
        cover.animate().cancel();
        cover.stopMorph();
        if (web != null) { content.removeView(web); web.destroy(); web = null; }
        cachedAssets.clear();
    }
}
