import { webview } from '@kit.ArkWeb';
import { AppTheme } from '../common/AppTheme';
import { PlatformTabBridge } from '../common/PlatformTabBridge';
import { ScanCodeVisibility } from '../common/ScanCodeVisibility';
import { SiteDataClearer } from '../common/SiteDataClearer';
import { TaobaoLoadGuard } from '../common/TaobaoLoadGuard';
import { UrlPolicy } from '../common/UrlPolicy';
import { WebAssets } from '../common/WebAssets';
import { PickupLoadingView } from './PickupLoadingView';

@Component
export struct TaobaoPage {
  bridge: PlatformTabBridge = new PlatformTabBridge();
  @Prop @Watch('onDarkChanged') dark: boolean = false;
  @Prop assumeLoggedOut: boolean = false;
  @Prop @Watch('onForegroundChanged') appInForeground: boolean = true;
  onSessionChanged: (signed: boolean) => void = () => {};
  onRequestLogout: () => void = () => {};
  onRequestResetSite: () => void = () => {};
  onOpenTaobaoApp: () => void = () => {};
  onSettled: () => void = () => {};

  @State private webMounted: boolean = false;
  @State private webKey: number = 0;
  @State private inlineVisible: boolean = false;
  @State private inlineKey: number = 0;
  @State private inlineTargetUrl: string = '';
  @State private coverVisible: boolean = true;
  @State private coverAnimating: boolean = false;
  @State private errorVisible: boolean = false;
  @State private errorTitleText: string = '取件页面暂未就绪';
  @State private errorDetailText: string = '';
  @State private showAppOption: boolean = true;

  private controller: webview.WebviewController = new webview.WebviewController();
  private inlineController: webview.WebviewController = new webview.WebviewController();
  private controllerAttached: boolean = false;
  private inlineAttached: boolean = false;

  private active: boolean = false;
  private prewarming: boolean = false;
  private combinedDisplayed: boolean = false;
  private servedDirectCombined: boolean = false;
  private forceRawEntry: boolean = false;
  private localAssumeLoggedOut: boolean = false;
  private loginVisible: boolean = false;
  private loginThemeReady: boolean = false;
  private needsFreshLoad: boolean = false;
  private failed: boolean = false;
  private generation: number = 0;
  private transitionStartedMs: number = 0;

  private pollTimer: number = -1;
  private mergedWatchTimer: number = -1;
  private loginFallbackTimer: number = -1;
  private readonly loadGuard: TaobaoLoadGuard = new TaobaoLoadGuard();

  private combinedMarkup: string = '';
  private officialIdentityScript: string = '';
  private combinedGateScript: string = '';
  private taobaoLoginChromeScript: string = '';
  private taobaoLoginThemeScript: string = '';
  private phoneThemeScript: string = '';
  private loginAgreementsScript: string = '';

  aboutToAppear(): void {
    this.localAssumeLoggedOut = this.assumeLoggedOut;
    this.officialIdentityScript = WebAssets.readText('official-identity.js');
    this.combinedGateScript = WebAssets.readText('login-ready.js').trim();
    this.taobaoLoginChromeScript = WebAssets.readText('taobao-login-chrome.js');
    this.taobaoLoginThemeScript = WebAssets.readText('taobao-login-theme.js');
    this.phoneThemeScript = WebAssets.readText('phone-theme.js');
    this.loginAgreementsScript = WebAssets.readText('login-agreements.js');

    const rawHtml = WebAssets.readText('taobao.html');
    const refreshCtrl = WebAssets.readText('refresh-controller.js');
    const pickupMotion = WebAssets.readText('pickup-motion.js');
    if (rawHtml.length > 0 && refreshCtrl.length > 0 && pickupMotion.length > 0) {
      this.combinedMarkup = rawHtml
        .replace('@@REFRESH_CONTROLLER@@', () => refreshCtrl)
        .replace('@@OFFICIAL_IDENTITY@@', () => this.officialIdentityScript)
        .replace('@@PICKUP_MOTION@@', () => pickupMotion)
        .replace('@@IDENTITY_URL@@', () => TaobaoPage.escapeHtml(UrlPolicy.TAOBAO_ENTRY))
        .replace('@@ADD_PACKAGE_URL@@', () => TaobaoPage.escapeHtml(UrlPolicy.TAOBAO_ADD_PACKAGE_ENTRY))
        .replace('@@PARCELS_URL@@', () => TaobaoPage.escapeHtml(UrlPolicy.TAOBAO_PARCELS_ENTRY));
    }

    this.bridge.attach(
      () => this.showPage(),
      () => this.prewarmPage(),
      () => this.pausePage(),
      () => this.resetSessionView(),
      (): boolean => this.goBack(),
      (cb: (visible: boolean) => void) => this.checkVisibleScanCode(cb),
      () => this.markUpgradeFreshLoad(),
      () => this.refreshAfterExternalLogin()
    );
  }

  aboutToDisappear(): void {
    this.clearTimers();
    this.bridge.detach();
  }

  private static escapeHtml(value: string): string {
    return value
      .replace(/&/g, '&amp;')
      .replace(/"/g, '&quot;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;');
  }

  private onForegroundChanged(): void {
    const now = Date.now();
    if (this.appInForeground && (this.active || this.prewarming)) {
      this.loadGuard.resume(now);
    } else {
      this.loadGuard.pause(now);
    }
  }

  private onDarkChanged(): void {
    const d = this.dark ? 'true' : 'false';
    if (this.webMounted && this.controllerAttached) {
      try {
        this.controller.runJavaScript(
          '(function(d){' +
            "if(typeof window.HandyCodeSetDark==='function')window.HandyCodeSetDark(d);" +
            'if(window.HandyCodeTaobaoLoginTheme)window.HandyCodeTaobaoLoginTheme.setDark(d);' +
            '})(' +
            d +
            ');'
        );
        if (this.phoneThemeScript.length > 0) {
          this.controller.runJavaScript(this.phoneThemeScript + '\nHandyCodePhoneTheme.setDark(' + d + ');');
        }
      } catch (_err) {
        // Ignore controller errors
      }
    }
    if (this.inlineVisible && this.inlineAttached && this.phoneThemeScript.length > 0) {
      try {
        this.inlineController.runJavaScript(this.phoneThemeScript + '\nHandyCodePhoneTheme.setDark(' + d + ');');
      } catch (_err) {
        // Ignore inline controller errors
      }
    }
  }

  private markUpgradeFreshLoad(): void {
    this.needsFreshLoad = true;
  }

  private showPage(): void {
    this.active = true;
    this.prewarming = false;
    this.localAssumeLoggedOut = this.assumeLoggedOut;
    if (this.combinedMarkup.length === 0) {
      this.showError('无法读取本地取件页面', '请重新安装应用后重试。', false);
      return;
    }
    if (!this.webMounted) {
      this.createWeb();
    }
    this.loadGuard.resume(Date.now());
    this.coverAnimating = this.coverVisible;
    this.startPollTimer();
  }

  private prewarmPage(): void {
    if (this.active || this.prewarming || this.webMounted || this.combinedMarkup.length === 0) {
      return;
    }
    this.localAssumeLoggedOut = this.assumeLoggedOut;
    this.prewarming = true;
    this.createWeb();
    this.loadGuard.resume(Date.now());
    this.coverAnimating = false;
    this.startPollTimer();
  }

  private pausePage(): void {
    this.active = false;
    this.prewarming = false;
    this.loadGuard.pause(Date.now());
    this.clearTimers();
    this.coverAnimating = false;
  }

  private resetSessionView(): void {
    this.pausePage();
    this.closeInline();
    this.generation += 1;
    this.combinedDisplayed = false;
    this.servedDirectCombined = false;
    this.forceRawEntry = false;
    this.loginVisible = false;
    this.loginThemeReady = false;
    this.failed = false;
    this.loadGuard.stop();
    this.controllerAttached = false;
    this.webMounted = false;
    this.errorVisible = false;
    this.coverVisible = true;
  }

  private refreshAfterExternalLogin(): void {
    if (!this.webMounted || !this.controllerAttached) {
      this.showPage();
      return;
    }
    try {
      this.controller
        .runJavaScript("(function(){if(typeof window.HandyCodeRefresh==='function'){window.HandyCodeRefresh();return true;}return false;})()")
        .then((res: string) => {
          if (!WebAssets.unwrapJsBool(res)) {
            this.reloadTaobao();
          }
        })
        .catch(() => {
          this.reloadTaobao();
        });
    } catch (_err) {
      this.reloadTaobao();
    }
  }

  private checkVisibleScanCode(cb: (visible: boolean) => void): void {
    if (
      !this.webMounted ||
      !this.controllerAttached ||
      !this.combinedDisplayed ||
      this.coverVisible ||
      this.inlineVisible
    ) {
      cb(false);
      return;
    }
    try {
      this.controller
        .runJavaScript(ScanCodeVisibility.SCRIPT)
        .then((res: string) => {
          cb(WebAssets.unwrapJsBool(res));
        })
        .catch(() => {
          cb(false);
        });
    } catch (_err) {
      cb(false);
    }
  }

  private goBack(): boolean {
    if (this.inlineVisible) {
      if (this.inlineAttached) {
        try {
          if (this.inlineController.accessBackward()) {
            this.inlineController.backward();
            return true;
          }
        } catch (_err) {
          // Fall through to closeInline
        }
      }
      this.closeInline();
      return true;
    }
    if (this.webMounted && this.controllerAttached && !this.combinedDisplayed) {
      try {
        if (this.controller.accessBackward()) {
          this.controller.backward();
          return true;
        }
      } catch (_err) {
        return false;
      }
    }
    return false;
  }

  private themedCombinedMarkup(): string {
    return this.combinedMarkup.replace(
      '<html lang="zh-CN">',
      '<html lang="zh-CN" data-hc-theme="' + (this.dark ? 'dark' : 'light') + '">'
    );
  }

  private buildDocStartScripts(): Array<ScriptItem> {
    const items: Array<ScriptItem> = [];
    if (this.taobaoLoginThemeScript.length > 0) {
      items.push({
        script: 'window.__HC_TAOBAO_DARK__=' + (this.dark ? 'true' : 'false') + ';\n' + this.taobaoLoginThemeScript,
        scriptRules: ['*']
      });
    }
    if (this.loginAgreementsScript.length > 0) {
      items.push({
        script: this.loginAgreementsScript,
        scriptRules: ['*']
      });
    }
    return items;
  }

  private createWeb(): void {
    this.controller = new webview.WebviewController();
    this.controllerAttached = false;
    this.servedDirectCombined = false;
    this.webKey += 1;
    this.beginLoading();
    this.webMounted = true;
  }

  private beginLoading(): void {
    this.failed = false;
    this.combinedDisplayed = false;
    this.loginVisible = false;
    this.loginThemeReady = false;
    this.stopMergedWatch();
    this.stopLoginFallback();
    this.transitionStartedMs = Date.now();
    this.loadGuard.stop();
    this.loadGuard.begin();
    if (this.appInForeground && (this.active || this.prewarming)) {
      this.loadGuard.resume(this.transitionStartedMs);
    }
    this.errorVisible = false;
    this.coverVisible = true;
    this.coverAnimating = this.active;
  }

  private reloadTaobao(): void {
    this.closeInline();
    this.needsFreshLoad = true;
    this.generation += 1;
    this.clearTimers();
    if (this.webMounted && this.controllerAttached) {
      SiteDataClearer.shared.clearHttpCache(this.controller);
    } else {
      SiteDataClearer.shared.clearHttpCache();
    }
    this.controllerAttached = false;
    this.webMounted = false;
    this.failed = false;
    this.combinedDisplayed = false;
    this.servedDirectCombined = false;
    this.loginVisible = false;
    this.loginThemeReady = false;
    this.errorVisible = false;
    this.coverVisible = true;
    this.coverAnimating = this.active;

    setTimeout(() => {
      if (this.active || this.prewarming) {
        this.createWeb();
        this.startPollTimer();
      }
    }, 30);
  }

  private closeInline(): void {
    this.inlineAttached = false;
    this.inlineVisible = false;
    this.inlineTargetUrl = '';
  }

  private showError(title: string, detail: string, allowApp: boolean): void {
    this.failed = true;
    this.loadGuard.stop();
    this.clearTimers();
    this.coverVisible = false;
    this.coverAnimating = false;
    this.errorTitleText = title;
    this.errorDetailText = detail;
    this.showAppOption = allowApp;
    this.errorVisible = true;
    if (this.prewarming && !this.active) {
      this.pausePage();
    }
    this.onSettled();
  }

  private clearTimers(): void {
    if (this.pollTimer !== -1) {
      clearInterval(this.pollTimer);
      this.pollTimer = -1;
    }
    this.stopMergedWatch();
    this.stopLoginFallback();
  }

  private stopMergedWatch(): void {
    if (this.mergedWatchTimer !== -1) {
      clearInterval(this.mergedWatchTimer);
      this.mergedWatchTimer = -1;
    }
  }

  private stopLoginFallback(): void {
    if (this.loginFallbackTimer !== -1) {
      clearTimeout(this.loginFallbackTimer);
      this.loginFallbackTimer = -1;
    }
  }

  private startPollTimer(): void {
    if (this.pollTimer !== -1) {
      clearInterval(this.pollTimer);
    }
    this.pollTimer = setInterval(() => {
      this.checkState();
    }, 550);
  }

  private fallbackToRawEntry(): void {
    if (!this.servedDirectCombined || this.forceRawEntry || !this.webMounted || !this.controllerAttached) {
      return;
    }
    this.servedDirectCombined = false;
    this.forceRawEntry = true;
    this.localAssumeLoggedOut = true;
    this.onSessionChanged(false);
    this.generation += 1;
    this.beginLoading();
    try {
      this.controller.loadUrl(UrlPolicy.TAOBAO_ENTRY);
    } catch (_err) {
      // Ignore loadUrl errors if detaching
    }
  }

  private checkState(): void {
    if (
      (!this.active && !this.prewarming) ||
      !this.webMounted ||
      !this.controllerAttached ||
      this.failed ||
      this.combinedDisplayed
    ) {
      return;
    }
    const remain = this.loadGuard.delay(Date.now());
    if (!this.loginVisible && remain === 0) {
      this.showError(
        '淘宝取件信息暂未加载完成',
        '官方网页暂未准备就绪，请检查网络后点“重新打开网页”重试；若持续超时可清除淘宝缓存重新登录。',
        true
      );
      return;
    }
    let currentUrl = '';
    try {
      currentUrl = this.controller.getUrl();
    } catch (_err) {
      return;
    }
    if (UrlPolicy.isTaobaoAuthUrl(currentUrl)) {
      this.handleLoginDetected();
      return;
    }
    if (!UrlPolicy.isTaobaoIdentityEntry(currentUrl) || this.officialIdentityScript.length === 0) {
      return;
    }
    const expectedGen = this.generation;
    if (this.servedDirectCombined) {
      try {
        this.controller
          .runJavaScript("!!document.getElementById('handycode-merged')")
          .then((res: string) => {
            if (this.generation === expectedGen && !this.combinedDisplayed && WebAssets.unwrapJsBool(res)) {
              this.markCombinedDisplayed(expectedGen);
            }
          })
          .catch(() => {});
      } catch (_err) {}
      return;
    }

    const probe =
      this.officialIdentityScript +
      '\n(function(){HandyCodeOfficialIdentity.watch(document);if(' +
      this.combinedGateScript +
      ")return 'gate';return HandyCodeOfficialIdentity.recover(document,Date.now());})()";
    try {
      this.controller
        .runJavaScript(probe)
        .then((raw: string) => {
          if (this.generation !== expectedGen || this.combinedDisplayed) {
            return;
          }
          const status = WebAssets.unwrapJsString(raw);
          if (status === 'gate' || status === 'ready') {
            this.applyCombined(expectedGen);
          } else if (status === 'login') {
            this.handleLoginDetected();
          } else {
            this.installObserverAndTheme();
          }
        })
        .catch(() => {});
    } catch (_err) {}
  }

  private installObserverAndTheme(): void {
    if (!this.webMounted || !this.controllerAttached) {
      return;
    }
    try {
      if (this.taobaoLoginChromeScript.length > 0) {
        this.controller.runJavaScript(this.taobaoLoginChromeScript);
      }
      if (this.officialIdentityScript.length > 0) {
        this.controller.runJavaScript(this.officialIdentityScript + '\nHandyCodeOfficialIdentity.watch(document);');
      }
      if (this.taobaoLoginThemeScript.length > 0) {
        this.controller.runJavaScript(
          'window.__HC_TAOBAO_DARK__=' + (this.dark ? 'true' : 'false') + ';\n' + this.taobaoLoginThemeScript
        );
      }
    } catch (_err) {}
  }

  private handleLoginDetected(): void {
    if (this.failed || this.combinedDisplayed) {
      return;
    }
    if (this.servedDirectCombined && !this.forceRawEntry) {
      this.fallbackToRawEntry();
      return;
    }
    if (!this.loginVisible) {
      this.loginVisible = true;
      this.loadGuard.stop();
      this.onSessionChanged(false);
      this.stopLoginFallback();
      this.loginFallbackTimer = setTimeout(() => {
        if (this.loginVisible && !this.failed && !this.combinedDisplayed) {
          this.commitRevealLogin();
        }
      }, 3500);
    }
    if (this.loginThemeReady || this.taobaoLoginThemeScript.length === 0) {
      this.commitRevealLogin();
    }
  }

  private commitRevealLogin(): void {
    this.stopLoginFallback();
    if (this.failed || this.combinedDisplayed) {
      return;
    }
    if (this.webMounted && this.controllerAttached && this.taobaoLoginChromeScript.length > 0) {
      try {
        this.controller.runJavaScript(this.taobaoLoginChromeScript);
      } catch (_err) {}
    }
    this.coverVisible = false;
    this.coverAnimating = false;
    this.errorVisible = false;
    if (this.prewarming && !this.active) {
      this.pausePage();
    }
    this.onSettled();
  }

  private markCombinedDisplayed(expectedGen: number): void {
    if (this.generation !== expectedGen || this.combinedDisplayed) {
      return;
    }
    this.stopLoginFallback();
    this.loadGuard.stop();
    this.combinedDisplayed = true;
    this.forceRawEntry = false;
    this.localAssumeLoggedOut = false;
    this.loginVisible = false;
    this.errorVisible = false;
    this.onSessionChanged(true);
    this.startMergedWatch(expectedGen);
  }

  private startMergedWatch(expectedGen: number): void {
    this.stopMergedWatch();
    this.mergedWatchTimer = setInterval(() => {
      this.waitForMergedPresentation(expectedGen);
    }, 80);
    this.waitForMergedPresentation(expectedGen);
  }

  private waitForMergedPresentation(expectedGen: number): void {
    if (this.generation !== expectedGen || !this.webMounted || !this.controllerAttached || !this.coverVisible) {
      this.stopMergedWatch();
      return;
    }
    if (Date.now() - this.transitionStartedMs >= 12000) {
      this.finishMergedReveal();
      return;
    }
    const readyScript =
      '(function(){' +
      "var a=document.getElementById('identity-content'),b=document.getElementById('parcels-content');" +
      'if(!a||!b)return false;' +
      'var r=!!(a.dataset.ready&&b.dataset.ready);' +
      'if(r&&window.HandyPickupMotion){' +
      'HandyPickupMotion.cancel(a);HandyPickupMotion.cancel(b);' +
      'return HandyPickupMotion.isSettled(a)&&HandyPickupMotion.isSettled(b);' +
      '}' +
      'return r;' +
      '})()';
    try {
      this.controller
        .runJavaScript(readyScript)
        .then((res: string) => {
          if (this.generation !== expectedGen || !this.coverVisible) {
            return;
          }
          if (WebAssets.unwrapJsBool(res) || Date.now() - this.transitionStartedMs >= 12000) {
            this.finishMergedReveal();
          }
        })
        .catch(() => {});
    } catch (_err) {}
  }

  private finishMergedReveal(): void {
    this.stopMergedWatch();
    this.errorVisible = false;
    this.coverVisible = false;
    this.coverAnimating = false;
    if (!this.active && this.prewarming) {
      this.pausePage();
    }
    this.onSettled();
  }

  private applyCombined(expectedGen: number): void {
    if (!this.webMounted || !this.controllerAttached) {
      return;
    }
    const quotedHtml = JSON.stringify(this.themedCombinedMarkup());
    const script =
      this.officialIdentityScript +
      '\n(function(){' +
      "if(document.getElementById('handycode-merged'))return true;" +
      'if(!(' +
      this.combinedGateScript +
      '))return false;' +
      'document.open();document.write(' +
      quotedHtml +
      ');document.close();' +
      "if(typeof window.HandyCodeSetDark==='function')window.HandyCodeSetDark(" +
      (this.dark ? 'true' : 'false') +
      ');' +
      'return true;' +
      '})()';
    try {
      this.controller
        .runJavaScript(script)
        .then((res: string) => {
          if (this.generation === expectedGen && WebAssets.unwrapJsBool(res)) {
            this.markCombinedDisplayed(expectedGen);
          }
        })
        .catch(() => {});
    } catch (_err) {}
  }

  private openInlineUrl(url: string): void {
    this.inlineController = new webview.WebviewController();
    this.inlineAttached = false;
    this.inlineTargetUrl = url;
    this.inlineKey += 1;
    this.inlineVisible = true;
  }

  build() {
    Stack() {
      if (this.webMounted) {
        Web({ src: UrlPolicy.TAOBAO_ENTRY, controller: this.controller })
          .id('taobao_web_' + this.webKey)
          .width('100%')
          .height('100%')
          .backgroundColor(Color.Transparent)
          .javaScriptAccess(true)
          .domStorageAccess(true)
          .fileAccess(false)
          .zoomAccess(false)
          .multiWindowAccess(true)
          .darkMode(WebDarkMode.Off)
          .javaScriptOnDocumentStart(this.buildDocStartScripts())
          .onControllerAttached(() => {
            this.controllerAttached = true;
            if (this.needsFreshLoad) {
              SiteDataClearer.shared.clearHttpCache(this.controller);
            }
          })
          .onInterceptRequest((event) => {
            if (!event) {
              return null;
            }
            const reqUrl = event.request.getRequestUrl();
            if (
              event.request.isMainFrame() &&
              !this.localAssumeLoggedOut &&
              !this.forceRawEntry &&
              !this.needsFreshLoad &&
              this.combinedMarkup.length > 0 &&
              UrlPolicy.isTaobaoIdentityEntry(reqUrl)
            ) {
              this.servedDirectCombined = true;
              const resp = new WebResourceResponse();
              resp.setResponseData(this.themedCombinedMarkup());
              resp.setResponseEncoding('utf-8');
              resp.setResponseMimeType('text/html');
              resp.setResponseCode(200);
              resp.setReasonMessage('OK');
              resp.setResponseIsReady(true);
              return resp;
            }
            return null;
          })
          .onLoadIntercept((event) => {
            if (!event) {
              return false;
            }
            const target = event.data.getRequestUrl();
            const isMain = event.data.isMainFrame();
            if (target === UrlPolicy.LOCAL_LOGOUT_ACTION) {
              if (isMain && this.combinedDisplayed) {
                this.onRequestLogout();
              }
              return true;
            }
            if (!isMain && this.servedDirectCombined && !this.forceRawEntry && UrlPolicy.isTaobaoAuthUrl(target)) {
              this.fallbackToRawEntry();
              return true;
            }
            if (
              isMain &&
              this.combinedDisplayed &&
              (UrlPolicy.isTaobaoPhonePage(target) ||
                UrlPolicy.isTaobaoAddPhonePage(target) ||
                UrlPolicy.isTaobaoAddPackagePage(target))
            ) {
              this.openInlineUrl(target);
              return true;
            }
            if (target === 'about:blank' || UrlPolicy.isAllowed(target)) {
              return false;
            }
            return true;
          })
          .onWindowNew((event) => {
            if (!event) {
              return;
            }
            const raw = event.targetUrl;
            const isBlank = raw.length === 0 || raw === 'about:blank';
            if (!isBlank && !UrlPolicy.isAllowed(raw)) {
              event.handler.setWebController(null);
              return;
            }
            if (
              isBlank ||
              UrlPolicy.isTaobaoPhonePage(raw) ||
              UrlPolicy.isTaobaoAddPhonePage(raw) ||
              UrlPolicy.isTaobaoAddPackagePage(raw)
            ) {
              this.inlineController = new webview.WebviewController();
              this.inlineAttached = false;
              this.inlineTargetUrl = '';
              this.inlineKey += 1;
              this.inlineVisible = true;
              event.handler.setWebController(this.inlineController);
              return;
            }
            event.handler.setWebController(null);
            if (this.controllerAttached) {
              try {
                this.controller.loadUrl(raw);
              } catch (_err) {}
            }
          })
          .onPageBegin(() => {
            this.generation += 1;
            if (!this.combinedDisplayed && !this.loginVisible) {
              this.beginLoading();
            }
          })
          .onPageEnd((event) => {
            if (this.needsFreshLoad) {
              this.needsFreshLoad = false;
            }
            if (!this.servedDirectCombined) {
              this.installObserverAndTheme();
            }
            const url = event ? event.url : '';
            if (!this.failed && UrlPolicy.isTaobaoAuthUrl(url)) {
              this.handleLoginDetected();
            } else {
              this.checkState();
            }
          })
          .onErrorReceive((event) => {
            if (event && event.request.isMainFrame() && !this.combinedDisplayed) {
              this.showError(
                '无法打开淘宝页面',
                '请检查网络后重试；若覆盖安装后持续异常，可清除淘宝缓存重新登录。',
                true
              );
            }
          })
          .onConsole((event) => {
            if (!event) {
              return false;
            }
            const value = event.message.getMessage();
            if (value === '__HANDYCODE_TAOBAO_LOGIN__:ready') {
              this.loginThemeReady = true;
              if (!this.combinedDisplayed && !this.failed) {
                this.loginVisible = true;
                this.onSessionChanged(false);
                this.commitRevealLogin();
              }
            } else if (value === '__HANDYCODE_PHASE__:login') {
              this.handleLoginDetected();
            } else if (value === '__HANDYCODE_PHASE__:ready') {
              this.onSessionChanged(true);
              this.checkState();
            } else if (value === '__HANDYCODE_PHASE__:merged') {
              this.markCombinedDisplayed(this.generation);
            }
            return false;
          })
      }

      if (this.coverVisible) {
        PickupLoadingView({
          dark: this.dark,
          singleCard: false,
          animating: this.coverAnimating
        })
      }

      if (this.errorVisible) {
        Column({ space: 10 }) {
          Text(this.errorTitleText)
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor(AppTheme.ink(this.dark))
            .textAlign(TextAlign.Center)

          Text(this.errorDetailText)
            .fontSize(13)
            .lineHeight(20)
            .fontColor(AppTheme.muted(this.dark))
            .textAlign(TextAlign.Center)
            .margin({ bottom: 6 })

          if (this.showAppOption) {
            Button('打开淘宝身份码')
              .type(ButtonType.Normal)
              .width('100%')
              .height(46)
              .borderRadius(10)
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor(AppTheme.ink(this.dark))
              .backgroundColor(Color.Transparent)
              .border({ width: 1, color: AppTheme.border(this.dark) })
              .onClick(() => {
                this.onOpenTaobaoApp();
              })
          }

          Button('重新打开网页')
            .type(ButtonType.Normal)
            .width('100%')
            .height(46)
            .borderRadius(10)
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .backgroundColor(AppTheme.ACCENT)
            .onClick(() => {
              this.reloadTaobao();
            })

          if (this.combinedMarkup.length > 0) {
            Button('清除淘宝缓存并重新登录')
              .type(ButtonType.Normal)
              .width('100%')
              .height(46)
              .borderRadius(10)
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor(AppTheme.ink(this.dark))
              .backgroundColor(Color.Transparent)
              .border({ width: 1, color: AppTheme.border(this.dark) })
              .onClick(() => {
                this.onRequestResetSite();
              })
          }
        }
        .width('100%')
        .height('100%')
        .padding({ left: 28, right: 28 })
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .backgroundColor(AppTheme.bg(this.dark))
      }

      if (this.inlineVisible) {
        Column() {
          Row() {
            Text('‹ 返回取件页')
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(AppTheme.accentText(this.dark))
              .height(40)
              .padding({ left: 12, right: 16 })
              .onClick(() => {
                this.closeInline();
                this.refreshAfterExternalLogin();
              })
          }
          .width('100%')
          .height(40)
          .backgroundColor(AppTheme.surface(this.dark))
          .alignItems(VerticalAlign.Center)

          ForEach(
            [this.inlineKey],
            (_k: number) => {
              Web({ src: this.inlineTargetUrl, controller: this.inlineController })
                .id('taobao_inline_' + this.inlineKey)
                .width('100%')
                .layoutWeight(1)
                .backgroundColor(AppTheme.bg(this.dark))
                .javaScriptAccess(true)
                .domStorageAccess(true)
                .fileAccess(false)
                .darkMode(WebDarkMode.Off)
                .onControllerAttached(() => {
                  this.inlineAttached = true;
                })
                .onLoadIntercept((event) => {
                  if (!event) {
                    return false;
                  }
                  const target = event.data.getRequestUrl();
                  return target !== 'about:blank' && !UrlPolicy.isAllowed(target);
                })
                .onPageEnd(() => {
                  if (this.inlineAttached && this.phoneThemeScript.length > 0) {
                    try {
                      this.inlineController.runJavaScript(
                        this.phoneThemeScript + '\nHandyCodePhoneTheme.setDark(' + (this.dark ? 'true' : 'false') + ');'
                      );
                    } catch (_err) {}
                  }
                })
                .onWindowExit(() => {
                  this.closeInline();
                  this.refreshAfterExternalLogin();
                })
            },
            (k: number) => 'taobao_inline_slot_' + k
          )
        }
        .width('100%')
        .height('100%')
        .backgroundColor(AppTheme.bg(this.dark))
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppTheme.bg(this.dark))
  }
}
