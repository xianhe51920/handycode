import { webview } from '@kit.ArkWeb';
import { geoLocationManager } from '@kit.LocationKit';
import { AppTheme } from '../common/AppTheme';
import { PddBundleCache } from '../common/PddBundleCache';
import { PlatformTabBridge } from '../common/PlatformTabBridge';
import { ScanCodeVisibility } from '../common/ScanCodeVisibility';
import { UrlPolicy } from '../common/UrlPolicy';
import { WebAssets } from '../common/WebAssets';
import { PickupLoadingView } from './PickupLoadingView';

interface PddGeocodePayload {
  code?: string;
  name?: string;
  detail?: string;
}

@Component
export struct PddPage {
  bridge: PlatformTabBridge = new PlatformTabBridge();
  @Prop @Watch('onDarkChanged') dark: boolean = false;
  onOpenClient: () => void = () => {};
  onSessionChanged: (signed: boolean) => void = () => {};
  onRequestLogout: () => void = () => {};
  onSettled: () => void = () => {};

  @State private webMounted: boolean = false;
  @State private webKey: number = 0;
  @State private coverVisible: boolean = true;
  @State private coverAnimating: boolean = false;
  @State private actionsBarVisible: boolean = false;
  @State private statusText: string = '正在打开官方身份码网页…';

  private controller: webview.WebviewController = new webview.WebviewController();
  private controllerAttached: boolean = false;
  private active: boolean = false;
  private prewarming: boolean = false;
  private pageCommitted: boolean = false;
  private sawLogin: boolean = false;
  private returnedAfterLogin: boolean = false;
  private layoutWorkflow: boolean = false;
  private navigationSeq: number = 0;
  private timeoutTimer: number = -1;

  private compatibilityScript: string = '';
  private phoneThemeScript: string = '';
  private loginClientScript: string = '';

  aboutToAppear(): void {
    this.compatibilityScript = [
      WebAssets.readText('pdd-same-origin.js'),
      WebAssets.readText('pdd-section-refresh.js'),
      WebAssets.readText('pickup-motion.js'),
      WebAssets.readText('pdd-layout.js')
    ]
      .filter((s: string) => s.length > 0)
      .join('\n');

    this.phoneThemeScript = WebAssets.readText('phone-theme.js');

    this.loginClientScript = [
      WebAssets.readText('login-agreements.js'),
      WebAssets.readText('pdd-login-client.js'),
      WebAssets.readText('pdd-login-notice.js')
    ]
      .filter((s: string) => s.length > 0)
      .join('\n');

    this.bridge.attach(
      () => this.showPage(),
      () => this.prewarmPage(),
      () => this.idlePage(),
      () => this.resetSessionView(),
      (): boolean => this.goBack(),
      (cb: (visible: boolean) => void) => this.checkVisibleScanCode(cb)
    );
  }

  aboutToDisappear(): void {
    this.clearNavTimeout();
    this.bridge.detach();
  }

  private onDarkChanged(): void {
    this.syncDark();
  }

  private showPage(): void {
    this.active = true;
    this.prewarming = false;
    this.setProjectionActive(true);
    if (!this.webMounted) {
      this.createWeb();
    } else {
      this.syncDark();
    }
    this.coverAnimating = this.coverVisible;
  }

  private prewarmPage(): void {
    if (this.active || this.prewarming || this.webMounted) {
      return;
    }
    this.prewarming = true;
    this.createWeb();
    this.coverAnimating = false;
    this.setProjectionActive(true);
  }

  private idlePage(): void {
    this.active = false;
    this.prewarming = false;
    this.coverAnimating = false;
    this.setProjectionActive(false);
  }

  private setProjectionActive(enabled: boolean): void {
    if (!this.webMounted || !this.controllerAttached) {
      return;
    }
    try {
      const current = this.controller.getUrl();
      if (UrlPolicy.isPddPackagePage(current)) {
        this.controller.runJavaScript(
          'window.HandyPddLayout&&window.HandyPddLayout.setActive(' + (enabled ? 'true' : 'false') + ');'
        );
      }
    } catch (_err) {}
  }

  private resetSessionView(): void {
    this.idlePage();
    this.clearNavTimeout();
    this.navigationSeq += 1;
    this.sawLogin = false;
    this.returnedAfterLogin = false;
    this.layoutWorkflow = false;
    this.pageCommitted = false;
    this.controllerAttached = false;
    this.webMounted = false;
    this.actionsBarVisible = false;
    this.coverVisible = true;
  }

  private checkVisibleScanCode(cb: (visible: boolean) => void): void {
    if (
      !this.webMounted ||
      !this.controllerAttached ||
      this.layoutWorkflow ||
      this.coverVisible ||
      !this.pageCommitted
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
    if (!this.webMounted || !this.controllerAttached) {
      return false;
    }
    if (this.layoutWorkflow) {
      try {
        this.controller.runJavaScript('window.HandyPddLayout&&window.HandyPddLayout.back();');
        return true;
      } catch (_err) {
        return false;
      }
    }
    try {
      if (this.controller.accessBackward()) {
        this.controller.backward();
        return true;
      }
    } catch (_err) {
      return false;
    }
    return false;
  }

  private buildDocStartScripts(): Array<ScriptItem> {
    const scripts: Array<ScriptItem> = [];
    if (this.compatibilityScript.length > 0) {
      scripts.push({
        script: 'window.__HC_DARK__=' + (this.dark ? 'true' : 'false') + ';\n' + this.compatibilityScript,
        scriptRules: ['*']
      });
    }
    if (this.loginClientScript.length > 0) {
      scripts.push({
        script: this.loginClientScript,
        scriptRules: ['*']
      });
    }
    return scripts;
  }

  private createWeb(): void {
    this.controller = new webview.WebviewController();
    this.controllerAttached = false;
    this.webKey += 1;
    this.showCover();
    this.webMounted = true;
  }

  private reload(): void {
    this.sawLogin = false;
    this.returnedAfterLogin = false;
    if (!this.webMounted || !this.controllerAttached) {
      this.showPage();
      return;
    }
    this.showCover();
    this.actionsBarVisible = false;
    try {
      this.controller.loadUrl(UrlPolicy.PDD_ENTRY);
    } catch (_err) {
      this.createWeb();
    }
  }

  private showCover(): void {
    this.coverVisible = true;
    this.coverAnimating = this.active;
  }

  private hideCover(): void {
    this.coverVisible = false;
    this.coverAnimating = false;
  }

  private clearNavTimeout(): void {
    if (this.timeoutTimer !== -1) {
      clearTimeout(this.timeoutTimer);
      this.timeoutTimer = -1;
    }
  }

  private syncDark(): void {
    if (!this.webMounted || !this.controllerAttached) {
      return;
    }
    const d = this.dark ? 'true' : 'false';
    let script =
      '(function(d){' +
      'window.__HC_DARK__=d;' +
      'var root=document.documentElement;' +
      "var bg=d?'#0f1218':'#f5f6f8';" +
      'if(root){' +
      "root.setAttribute('data-hc-theme',d?'dark':'light');" +
      "root.style.setProperty('background',bg,'important');" +
      "root.style.setProperty('background-color',bg,'important');" +
      '}' +
      'if(document.body){' +
      "document.body.style.setProperty('background',bg,'important');" +
      "document.body.style.setProperty('background-color',bg,'important');" +
      '}' +
      "if(typeof window.HandyCodeSetDark==='function')window.HandyCodeSetDark(d);" +
      '})(' +
      d +
      ');';
    if (this.phoneThemeScript.length > 0) {
      script += '\n' + this.phoneThemeScript + '\nHandyCodePhoneTheme.setDark(' + d + ');';
    }
    try {
      this.controller.runJavaScript(script);
    } catch (_err) {}
  }

  private resolveStationCoords(rawPayload: string): void {
    let code = '';
    let name = '';
    let detail = '';
    try {
      const parsed = JSON.parse(rawPayload) as PddGeocodePayload;
      if (parsed.code !== undefined && parsed.code.length > 0) {
        code = parsed.code;
        name = (parsed.name ?? '').trim();
        detail = (parsed.detail ?? '').trim();
      }
    } catch (_err) {
      const parts = rawPayload.split('\t');
      if (parts.length > 0 && parts[0].length > 0) {
        code = parts[0];
        detail = parts.length > 1 ? parts[1].trim() : '';
        name = parts.length > 2 ? parts[2].trim() : '';
      }
    }
    if (code.length === 0) {
      return;
    }

    const candidates: string[] = [
      name,
      (name + ' ' + detail).trim(),
      (detail + ' ' + name).trim(),
      detail
    ];
    const queries: string[] = [];
    for (let i = 0; i < candidates.length; i++) {
      const q = candidates[i];
      if (q.length > 0 && queries.indexOf(q) < 0) {
        queries.push(q);
      }
    }

    this.tryGeocodeIndex(code, queries, 0);
  }

  private tryGeocodeIndex(code: string, queries: string[], index: number): void {
    if (index >= queries.length) {
      this.reportStationCoords(code, 0, 0);
      return;
    }
    try {
      if (!geoLocationManager.isGeocoderAvailable()) {
        this.reportStationCoords(code, 0, 0);
        return;
      }
      geoLocationManager
        .getAddressesFromLocationName({
          description: queries[index],
          maxItems: 1
        })
        .then((list: Array<geoLocationManager.GeoAddress>) => {
          if (
            list.length > 0 &&
            list[0].longitude !== undefined &&
            list[0].latitude !== undefined &&
            (list[0].longitude !== 0 || list[0].latitude !== 0)
          ) {
            this.reportStationCoords(code, list[0].longitude, list[0].latitude);
          } else {
            this.tryGeocodeIndex(code, queries, index + 1);
          }
        })
        .catch(() => {
          this.tryGeocodeIndex(code, queries, index + 1);
        });
    } catch (_err) {
      this.reportStationCoords(code, 0, 0);
    }
  }

  private reportStationCoords(code: string, lng: number, lat: number): void {
    if (!this.webMounted || !this.controllerAttached) {
      return;
    }
    const quotedCode = JSON.stringify(code);
    try {
      this.controller.runJavaScript(
        'window.__hcOnStationCoords&&window.__hcOnStationCoords(' + quotedCode + ',' + lng + ',' + lat + ');'
      );
    } catch (_err) {}
  }

  build() {
    Column() {
      if (this.actionsBarVisible) {
        Row({ space: 8 }) {
          Text(this.statusText)
            .fontSize(12)
            .fontColor(AppTheme.muted(this.dark))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)

          Text('重试')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(AppTheme.accentText(this.dark))
            .padding({ left: 6, right: 6, top: 6, bottom: 6 })
            .onClick(() => {
              this.reload();
            })

          Text('打开客户端')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(AppTheme.accentText(this.dark))
            .padding({ left: 6, right: 4, top: 6, bottom: 6 })
            .onClick(() => {
              this.onOpenClient();
            })
        }
        .width('100%')
        .height(40)
        .padding({ left: 12, right: 10 })
        .backgroundColor(AppTheme.surface(this.dark))
        .alignItems(VerticalAlign.Center)
      }

      Stack() {
        if (this.webMounted) {
          Web({ src: UrlPolicy.PDD_ENTRY, controller: this.controller })
            .key('pdd_web_' + this.webKey)
            .width('100%')
            .height('100%')
            .backgroundColor(Color.Transparent)
            .javaScriptAccess(true)
            .domStorageAccess(true)
            .fileAccess(false)
            .zoomAccess(false)
            .darkMode(WebDarkMode.Off)
            .javaScriptOnDocumentStart(this.buildDocStartScripts())
            .onControllerAttached(() => {
              this.controllerAttached = true;
            })
            .onInterceptRequest((event) => {
              if (!event) {
                return null;
              }
              return PddBundleCache.intercept(event.request.getRequestUrl());
            })
            .onLoadIntercept((event) => {
              if (!event) {
                return false;
              }
              const target = event.data.getRequestUrl();
              const isMain = event.data.isMainFrame();
              const isGesture = event.data.isRequestGesture();
              let current = '';
              if (this.controllerAttached) {
                try {
                  current = this.controller.getUrl();
                } catch (_err) {}
              }
              if (target === UrlPolicy.LOCAL_LOGOUT_ACTION) {
                if (isMain && UrlPolicy.isPddPackagePage(current) && !this.layoutWorkflow) {
                  this.onRequestLogout();
                }
                return true;
              }
              if (UrlPolicy.opensPddIdentity(current, target, isMain, isGesture)) {
                this.onOpenClient();
                return true;
              }
              if (!isMain || UrlPolicy.isPddAllowed(target)) {
                if (isMain && UrlPolicy.isPddLoginPage(target)) {
                  this.sawLogin = true;
                  this.onSessionChanged(false);
                }
                return false;
              }
              this.actionsBarVisible = true;
              this.statusText = '网页请求打开其他地址，请使用官方登录页';
              return true;
            })
            .onPageBegin((event) => {
              this.navigationSeq += 1;
              const expected = this.navigationSeq;
              this.pageCommitted = false;
              this.layoutWorkflow = false;
              this.showCover();
              this.actionsBarVisible = false;
              const url = event ? event.url : '';
              if (UrlPolicy.isPddLoginPage(url)) {
                this.sawLogin = true;
                this.onSessionChanged(false);
              }
              this.clearNavTimeout();
              this.timeoutTimer = setTimeout(() => {
                if (this.navigationSeq === expected && this.coverVisible) {
                  this.actionsBarVisible = true;
                  this.statusText = '页面暂未就绪，请点重试';
                  if (this.prewarming && !this.active) {
                    this.idlePage();
                  }
                  this.onSettled();
                }
              }, 18000);
            })
            .onPageEnd((event) => {
              this.pageCommitted = true;
              this.syncDark();
              const url = event ? event.url : '';
              if (UrlPolicy.isPddLoginPage(url)) {
                this.sawLogin = true;
                this.onSessionChanged(false);
              }
              const parts = UrlPolicy.httpsComponents(url);
              if (parts !== null && parts.path === '/index.html' && this.sawLogin && !this.returnedAfterLogin) {
                this.returnedAfterLogin = true;
                try {
                  this.controller.loadUrl(UrlPolicy.PDD_ENTRY);
                  return;
                } catch (_err) {}
              }
              if (this.loginClientScript.length > 0 && this.controllerAttached) {
                try {
                  this.controller.runJavaScript(this.loginClientScript);
                } catch (_err) {}
              }
              if (!UrlPolicy.isPddPackagePage(url)) {
                this.clearNavTimeout();
                this.hideCover();
                if (this.prewarming && !this.active) {
                  this.idlePage();
                }
                this.onSettled();
              }
            })
            .onErrorReceive((event) => {
              if (event && event.request.isMainFrame()) {
                this.actionsBarVisible = true;
                this.statusText = '网页未打开，请检查网络后重试';
                this.hideCover();
                if (this.prewarming && !this.active) {
                  this.idlePage();
                }
                this.onSettled();
              }
            })
            .onConsole((event) => {
              if (!event) {
                return false;
              }
              const value = event.message.getMessage();
              const geocodePrefix = '__HANDYCODE_PDD_GEOCODE__:';
              if (value.startsWith(geocodePrefix)) {
                this.resolveStationCoords(value.slice(geocodePrefix.length));
                return false;
              }
              if (value === '__HANDYCODE_PDD_AUTH__:signed-in') {
                this.onSessionChanged(true);
                return false;
              }
              const layoutPrefix = '__HANDYCODE_PDD_LAYOUT__:';
              if (value.startsWith(layoutPrefix)) {
                const phase = value.slice(layoutPrefix.length);
                this.layoutWorkflow = phase === 'source';
                this.syncDark();
                if (phase === 'cards' || phase === 'source') {
                  this.clearNavTimeout();
                  this.actionsBarVisible = false;
                  this.hideCover();
                  if (phase === 'cards') {
                    this.onSessionChanged(true);
                    if (this.prewarming && !this.active) {
                      this.idlePage();
                    }
                    this.onSettled();
                  }
                }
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
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppTheme.bg(this.dark))
  }
}
