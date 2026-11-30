import { webview } from '@kit.ArkWeb';
import { AppTheme } from '../common/AppTheme';
import { JdUrlPolicy } from '../common/JdUrlPolicy';
import { PlatformTabBridge } from '../common/PlatformTabBridge';
import { ScanCodeVisibility } from '../common/ScanCodeVisibility';
import { WebAssets } from '../common/WebAssets';
import { WindowManager } from '../common/WindowManager';
import { PickupLoadingView } from './PickupLoadingView';

interface JdIdentitySnapshot {
  href?: string;
  ready?: boolean;
  refreshing?: boolean;
  failed?: boolean;
  height?: number;
}

export interface JdOrderItem {
  id?: string;
  name?: string;
  image?: string;
  station?: string;
  status?: string;
  detail?: string;
  code?: string;
  arrived?: boolean;
  link?: string;
}

interface JdOrdersSnapshot {
  href?: string;
  login?: boolean;
  problem?: string;
  ready?: boolean;
  orders?: JdOrderItem[];
}

export class JdIdentityBridge {
  onResume: (() => void) | null = null;
  onPrewarm: (() => void) | null = null;
  onPause: (() => void) | null = null;
  onReset: (() => void) | null = null;
  onRetrySharedLogin: (() => void) | null = null;
  onCheckScan: ((cb: (visible: boolean) => void) => void) | null = null;
}

@Component
struct JdIdentityCard {
  cardBridge: JdIdentityBridge = new JdIdentityBridge();
  @Prop @Watch('onDarkChanged') dark: boolean = false;
  onStateChanged: (signedIn: boolean, loading: boolean, wantsLogin: boolean) => void = () => {};

  @State private webMounted: boolean = false;
  @State private webKey: number = 0;
  @State private loading: boolean = true;
  @State private signedIn: boolean = false;
  @State private loginRequired: boolean = false;
  @State private loginOpen: boolean = false;
  @State private errorText: string = '';
  @State private contentHeight: number = 220;
  @State private activeState: boolean = false;
  @State private prewarmingState: boolean = false;

  private controller: webview.WebviewController = new webview.WebviewController();
  private controllerAttached: boolean = false;
  private generation: number = 0;
  private deadlineMs: number = 0;
  private pollTimer: number = -1;

  private identityScript: string = '';
  private loginThemeScript: string = '';

  aboutToAppear(): void {
    this.identityScript = WebAssets.readText('jd-identity.js');
    this.loginThemeScript = [
      WebAssets.readText('login-agreements.js'),
      WebAssets.readText('jd-login-theme.js')
    ]
      .filter((s: string) => s.length > 0)
      .join('\n');

    this.cardBridge.onResume = () => this.resumePage();
    this.cardBridge.onPrewarm = () => this.prewarmPage();
    this.cardBridge.onPause = () => this.pausePage();
    this.cardBridge.onReset = () => this.resetSessionView();
    this.cardBridge.onRetrySharedLogin = () => this.retryAfterSharedLogin();
    this.cardBridge.onCheckScan = (cb: (visible: boolean) => void) => this.checkVisibleScanCode(cb);
  }

  aboutToDisappear(): void {
    this.stopPoll();
  }

  private onDarkChanged(): void {
    if (this.webMounted && this.controllerAttached) {
      const d = this.dark ? 'true' : 'false';
      try {
        this.controller.runJavaScript(
          'window.HandyJdIdentity&&window.HandyJdIdentity.setDark(' +
            d +
            ');window.HandyCodeJdLoginTheme&&window.HandyCodeJdLoginTheme.setDark(' +
            d +
            ');'
        );
      } catch (_err) {}
    }
  }

  private notifyParent(): void {
    this.onStateChanged(this.signedIn, this.loading, this.loginOpen);
  }

  private resumePage(): void {
    this.prewarmingState = false;
    this.activeState = true;
    if (!this.webMounted && this.identityScript.length > 0) {
      this.createWeb();
    }
    this.startPoll();
    this.notifyParent();
  }

  private prewarmPage(): void {
    if (this.webMounted || this.identityScript.length === 0) {
      return;
    }
    this.prewarmingState = true;
    this.activeState = true;
    this.createWeb();
    this.startPoll();
    this.notifyParent();
  }

  private pausePage(): void {
    this.activeState = false;
    this.prewarmingState = false;
    this.stopPoll();
  }

  private retryAfterSharedLogin(): void {
    if (this.loginRequired || this.errorText.length > 0 || this.loading) {
      this.reload();
    }
  }

  private resetSessionView(): void {
    this.pausePage();
    this.generation += 1;
    this.signedIn = false;
    this.loginRequired = false;
    this.loginOpen = false;
    this.loading = true;
    this.errorText = '';
    this.controllerAttached = false;
    this.webMounted = false;
    this.notifyParent();
  }

  private checkVisibleScanCode(cb: (visible: boolean) => void): void {
    if (!this.webMounted || !this.controllerAttached || !this.signedIn || this.loginOpen || this.loading) {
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

  private startPoll(): void {
    this.stopPoll();
    this.pollTimer = setInterval(() => {
      this.sample();
    }, 280);
  }

  private stopPoll(): void {
    if (this.pollTimer !== -1) {
      clearInterval(this.pollTimer);
      this.pollTimer = -1;
    }
  }

  private buildDocStartScripts(): Array<ScriptItem> {
    const items: Array<ScriptItem> = [];
    if (this.loginThemeScript.length > 0) {
      items.push({
        script:
          this.loginThemeScript +
          '\nwindow.HandyCodeJdLoginTheme&&window.HandyCodeJdLoginTheme.setDark(' +
          (this.dark ? 'true' : 'false') +
          ');',
        scriptRules: ['*']
      });
    }
    return items;
  }

  private createWeb(): void {
    this.controller = new webview.WebviewController();
    this.controllerAttached = false;
    this.webKey += 1;
    this.beginLoading();
    this.webMounted = true;
  }

  private beginLoading(): void {
    this.loading = true;
    this.loginRequired = false;
    this.errorText = '';
    this.deadlineMs = Date.now() + 18000;
    this.notifyParent();
  }

  private reload(): void {
    if (!this.webMounted || !this.controllerAttached) {
      this.resumePage();
      return;
    }
    this.generation += 1;
    this.beginLoading();
    try {
      this.controller.loadUrl(JdUrlPolicy.IDENTITY);
    } catch (_err) {
      this.createWeb();
    }
  }

  private handleNoticeTap(): void {
    if (this.loginRequired) {
      this.loginOpen = true;
      this.notifyParent();
    } else {
      this.reload();
    }
  }

  private sample(): void {
    if (!this.activeState || !this.webMounted || !this.controllerAttached) {
      return;
    }
    if (this.loading && !this.loginRequired && Date.now() > this.deadlineMs) {
      this.loading = false;
      this.errorText = '京东身份码加载超时，请点击重试';
      this.notifyParent();
      return;
    }
    let currentUrl = '';
    try {
      currentUrl = this.controller.getUrl();
    } catch (_err) {
      return;
    }
    if (JdUrlPolicy.isLoginHost(currentUrl)) {
      this.loading = false;
      this.loginRequired = true;
      this.signedIn = false;
      this.notifyParent();
      return;
    }
    if (!JdUrlPolicy.isIdentity(currentUrl) || this.identityScript.length === 0) {
      return;
    }
    const expected = this.generation;
    const d = this.dark ? 'true' : 'false';
    const js =
      this.identityScript +
      '\n;(function(){if(!window.HandyJdIdentity)return "";window.HandyJdIdentity.setDark(' +
      d +
      ');return JSON.stringify(window.HandyJdIdentity.snapshot());})()';
    try {
      this.controller
        .runJavaScript(js)
        .then((raw: string) => {
          if (this.generation !== expected) {
            return;
          }
          const jsonStr = WebAssets.unwrapJsString(raw);
          if (jsonStr.length === 0) {
            return;
          }
          try {
            const snap = JSON.parse(jsonStr) as JdIdentitySnapshot;
            if (
              snap.height !== undefined &&
              snap.height >= 180 &&
              snap.height <= 560 &&
              Math.abs(snap.height - this.contentHeight) > 1
            ) {
              this.contentHeight = snap.height;
            }
            if (snap.ready === true) {
              this.loading = false;
              this.loginRequired = false;
              this.loginOpen = false;
              this.signedIn = true;
              this.errorText = '';
              this.notifyParent();
            } else if (snap.failed === true) {
              this.loading = false;
              this.errorText = '京东身份码暂时不可用，请点击重试';
              this.notifyParent();
            }
          } catch (_err) {
            // Ignore malformed snapshot JSON
          }
        })
        .catch(() => {});
    } catch (_err) {}
  }

  build() {
    Column() {
      Row() {
        Text('身份码')
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppTheme.ink(this.dark))
          .layoutWeight(1)

        Text(this.loading ? '刷新中' : '刷新')
          .fontSize(12)
          .fontColor(this.loading ? AppTheme.muted(this.dark) : AppTheme.accentText(this.dark))
          .padding({ left: 8, top: 6, bottom: 6 })
          .enabled(!this.loading)
          .onClick(() => {
            if (!this.loading) {
              this.reload();
            }
          })
      }
      .width('100%')
      .height(53)
      .padding({ left: 14, right: 14 })
      .alignItems(VerticalAlign.Center)

      Divider()
        .strokeWidth(1)
        .color(AppTheme.divider(this.dark))

      Stack({ alignContent: Alignment.Center }) {
        if (this.webMounted) {
          Web({ src: JdUrlPolicy.IDENTITY, controller: this.controller })
            .key('jd_identity_web_' + this.webKey)
            .width('100%')
            .height('100%')
            .backgroundColor(Color.Transparent)
            .visibility(this.signedIn || this.loginOpen ? Visibility.Visible : Visibility.Hidden)
            .javaScriptAccess(true)
            .domStorageAccess(true)
            .fileAccess(false)
            .zoomAccess(false)
            .darkMode(WebDarkMode.Off)
            .javaScriptOnDocumentStart(this.buildDocStartScripts())
            .onControllerAttached(() => {
              this.controllerAttached = true;
            })
            .onLoadIntercept((event) => {
              if (!event) {
                return false;
              }
              return !JdUrlPolicy.allowed(event.data.getRequestUrl());
            })
            .onPageEnd(() => {
              this.sample();
            })
            .onErrorReceive((event) => {
              if (event && event.request.isMainFrame()) {
                this.loading = false;
                this.errorText = '京东身份码暂时无法连接，请点击重试';
                this.notifyParent();
              }
            })
            .onConsole((event) => {
              if (!event) {
                return false;
              }
              const text = event.message.getMessage();
              const prefix = '__HANDYCODE_JD_IDENTITY_HEIGHT__:';
              if (text.startsWith(prefix)) {
                const val = Number(text.slice(prefix.length));
                if (!Number.isNaN(val) && val >= 180 && val <= 560) {
                  this.contentHeight = val;
                }
              }
              return false;
            })
        }

        if (this.loading && !this.loginOpen) {
          PickupLoadingView({
            dark: this.dark,
            singleCard: true,
            animating: this.activeState && !this.prewarmingState
          })
        }

        if (!this.loading && !this.signedIn && !this.loginOpen) {
          Text(this.loginRequired ? '请在京东官方页面登录身份码\n点击继续登录' : this.errorText)
            .fontSize(14)
            .lineHeight(22)
            .fontColor(AppTheme.muted(this.dark))
            .textAlign(TextAlign.Center)
            .padding(20)
            .width('100%')
            .height('100%')
            .onClick(() => {
              this.handleNoticeTap();
            })
        }
      }
      .width('100%')
      .height(this.loginOpen ? 460 : this.contentHeight)
    }
    .width('100%')
    .backgroundColor(this.loginOpen ? AppTheme.bg(this.dark) : AppTheme.surface(this.dark))
    .borderRadius(this.loginOpen ? 0 : 16)
    .border({
      width: this.loginOpen ? 0 : 1,
      color: AppTheme.border(this.dark)
    })
    .clip(true)
  }
}

@Component
export struct JdPage {
  bridge: PlatformTabBridge = new PlatformTabBridge();
  @Prop @Watch('onDarkChanged') dark: boolean = false;
  onSessionChanged: (signed: boolean) => void = () => {};
  onRequestLogout: () => void = () => {};
  onSettled: () => void = () => {};

  @State private webMounted: boolean = false;
  @State private webKey: number = 0;
  @State private loading: boolean = true;
  @State private loginVisible: boolean = false;
  @State private orderSignedIn: boolean = false;
  @State private identitySignedIn: boolean = false;
  @State private identityLoading: boolean = true;
  @State private identityWantsLogin: boolean = false;
  @State private orders: JdOrderItem[] = [];
  @State private hasSnapshot: boolean = false;
  @State private errorMessage: string = '';
  @State private isBusyError: boolean = false;
  @State private pausedState: boolean = true;
  @State private prewarmingState: boolean = false;

  private readonly identityBridge: JdIdentityBridge = new JdIdentityBridge();
  private controller: webview.WebviewController = new webview.WebviewController();
  private controllerAttached: boolean = false;
  private generation: number = 0;
  private deadlineMs: number = 0;
  private pollTimer: number = -1;

  private ordersScript: string = '';
  private loginThemeScript: string = '';

  aboutToAppear(): void {
    this.ordersScript = WebAssets.readText('jd-orders.js');
    this.loginThemeScript = [
      WebAssets.readText('login-agreements.js'),
      WebAssets.readText('jd-login-theme.js')
    ]
      .filter((s: string) => s.length > 0)
      .join('\n');

    this.bridge.attach(
      () => this.showPage(),
      () => this.prewarmPage(),
      () => this.pausePage(),
      () => this.resetSessionView(),
      (): boolean => this.goBack(),
      (cb: (visible: boolean) => void) => this.checkVisibleScanCode(cb)
    );
  }

  aboutToDisappear(): void {
    this.stopPoll();
    this.bridge.detach();
  }

  private onDarkChanged(): void {
    if (this.webMounted && this.controllerAttached) {
      try {
        const current = this.controller.getUrl();
        if (JdUrlPolicy.isLoginHost(current)) {
          this.controller.runJavaScript(
            'window.HandyCodeJdLoginTheme&&window.HandyCodeJdLoginTheme.setDark(' +
              (this.dark ? 'true' : 'false') +
              ');'
          );
        }
      } catch (_err) {}
    }
  }

  private showPage(): void {
    this.prewarmingState = false;
    this.pausedState = false;
    if (this.identityBridge.onResume !== null) {
      this.identityBridge.onResume();
    }
    if (!this.webMounted && this.ordersScript.length > 0) {
      this.createWeb();
    }
    this.startPoll(450);
    this.sample();
  }

  private prewarmPage(): void {
    if (this.webMounted || this.ordersScript.length === 0 || !this.pausedState) {
      return;
    }
    this.prewarmingState = true;
    this.pausedState = false;
    if (this.identityBridge.onPrewarm !== null) {
      this.identityBridge.onPrewarm();
    }
    this.createWeb();
    this.startPoll(350);
    this.sample();
  }

  private pausePage(): void {
    this.pausedState = true;
    this.prewarmingState = false;
    this.stopPoll();
    if (this.identityBridge.onPause !== null) {
      this.identityBridge.onPause();
    }
  }

  private checkSettled(): void {
    if (this.loading || (this.identityLoading && !this.loginVisible)) {
      return;
    }
    if (this.prewarmingState && !this.pausedState) {
      this.pausePage();
    }
    this.onSettled();
  }

  private resetSessionView(): void {
    this.pausePage();
    if (this.identityBridge.onReset !== null) {
      this.identityBridge.onReset();
    }
    this.orderSignedIn = false;
    this.identitySignedIn = false;
    this.identityWantsLogin = false;
    this.loginVisible = false;
    this.loading = true;
    this.hasSnapshot = false;
    this.orders = [];
    this.errorMessage = '';
    this.isBusyError = false;
    this.generation += 1;
    this.controllerAttached = false;
    this.webMounted = false;
  }

  private checkVisibleScanCode(cb: (visible: boolean) => void): void {
    if (this.loginVisible || this.identityBridge.onCheckScan === null) {
      cb(false);
    } else {
      this.identityBridge.onCheckScan(cb);
    }
  }

  private goBack(): boolean {
    if (this.loginVisible && this.webMounted && this.controllerAttached) {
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

  private startPoll(intervalMs: number): void {
    this.stopPoll();
    this.pollTimer = setInterval(() => {
      this.sample();
    }, intervalMs);
  }

  private stopPoll(): void {
    if (this.pollTimer !== -1) {
      clearInterval(this.pollTimer);
      this.pollTimer = -1;
    }
  }

  private buildDocStartScripts(): Array<ScriptItem> {
    const scripts: Array<ScriptItem> = [];
    if (this.ordersScript.length > 0) {
      scripts.push({ script: this.ordersScript, scriptRules: ['*'] });
    }
    if (this.loginThemeScript.length > 0) {
      scripts.push({ script: this.loginThemeScript, scriptRules: ['*'] });
    }
    return scripts;
  }

  private createWeb(): void {
    this.controller = new webview.WebviewController();
    this.controllerAttached = false;
    this.webKey += 1;
    this.beginLoading();
    this.webMounted = true;
  }

  private beginLoading(): void {
    this.loading = true;
    this.loginVisible = false;
    this.errorMessage = '';
    this.isBusyError = false;
    this.deadlineMs = Date.now() + 18000;
  }

  private reloadOrders(): void {
    if (!this.webMounted || !this.controllerAttached) {
      this.showPage();
      return;
    }
    this.generation += 1;
    this.beginLoading();
    try {
      this.controller.loadUrl(JdUrlPolicy.ORDERS);
    } catch (_err) {
      this.createWeb();
    }
  }

  private setOrderSignedIn(value: boolean): void {
    const was = this.orderSignedIn;
    this.orderSignedIn = value;
    this.onSessionChanged(this.orderSignedIn || this.identitySignedIn);
    if (value && !was && this.identityBridge.onRetrySharedLogin !== null) {
      this.identityBridge.onRetrySharedLogin();
    }
  }

  private sample(): void {
    if (this.pausedState || !this.webMounted || !this.controllerAttached || this.ordersScript.length === 0) {
      return;
    }
    if (this.loading && !this.loginVisible && Date.now() > this.deadlineMs) {
      this.loading = false;
      this.errorMessage = '读取订单超时，请稍后重试。';
      this.isBusyError = false;
      this.checkSettled();
      return;
    }
    let currentUrl = '';
    try {
      currentUrl = this.controller.getUrl();
    } catch (_err) {
      return;
    }
    if (!JdUrlPolicy.allowed(currentUrl)) {
      return;
    }
    const expected = this.generation;
    const prefix = JdUrlPolicy.isLoginHost(currentUrl)
      ? this.loginThemeScript +
        '\nwindow.HandyCodeJdLoginTheme&&window.HandyCodeJdLoginTheme.setDark(' +
        (this.dark ? 'true' : 'false') +
        ');\n'
      : '';
    const probe =
      prefix +
      this.ordersScript +
      '\n;(function(){return window.HandyJdOrders?JSON.stringify(window.HandyJdOrders.snapshot()):"";})()';
    try {
      this.controller
        .runJavaScript(probe)
        .then((raw: string) => {
          if (this.generation !== expected) {
            return;
          }
          const jsonStr = WebAssets.unwrapJsString(raw);
          if (jsonStr.length === 0) {
            return;
          }
          try {
            const data = JSON.parse(jsonStr) as JdOrdersSnapshot;
            if (data.login === true) {
              this.setOrderSignedIn(false);
              this.loginVisible = true;
              this.loading = false;
              this.checkSettled();
              return;
            }
            const problem = data.problem ?? '';
            const ready = data.ready === true;
            if (!ready && problem.length === 0) {
              return;
            }
            if (problem.length > 0) {
              this.loading = false;
              this.loginVisible = false;
              this.isBusyError = problem === 'busy';
              this.errorMessage = this.isBusyError
                ? '京东订单页面当前繁忙，请稍后点刷新重试。'
                : '京东官方订单页暂时无法加载，请稍后重试。';
              this.checkSettled();
              return;
            }
            this.setOrderSignedIn(true);
            this.hasSnapshot = true;
            this.orders = data.orders ?? [];
            this.loading = false;
            this.loginVisible = false;
            this.errorMessage = '';
            this.isBusyError = false;
            this.checkSettled();
          } catch (_err) {}
        })
        .catch(() => {});
    } catch (_err) {}
  }

  private visibleOrders(): JdOrderItem[] {
    const result: JdOrderItem[] = [];
    for (let i = 0; i < this.orders.length; i++) {
      const item = this.orders[i];
      const code = item.code ?? '';
      const status = item.status ?? '';
      const arrived =
        item.arrived === true ||
        status.indexOf('待取') >= 0 ||
        status.indexOf('待自提') >= 0 ||
        status.indexOf('待提货') >= 0;
      if (code.length > 0 || arrived) {
        result.push(item);
      }
    }
    return result;
  }

  private emptyExplanation(): string {
    if (this.isBusyError) {
      return '京东订单页面当前繁忙，请稍后点刷新重试。';
    }
    if (this.hasSnapshot) {
      return this.errorMessage.length === 0
        ? '包裹到站后，可在这里查看取件码。'
        : '上次查询暂无待取包裹，本次刷新未完成，请稍后重试。';
    }
    return this.errorMessage;
  }

  private openJdAppLogistics(orderId: string, orderLink: string): void {
    const params: Record<string, string> = {
      'category': 'jump'
    };
    if (orderId.length > 0) {
      params['des'] = 'orderTrack';
      params['orderId'] = orderId;
    } else if (JdUrlPolicy.allowed(orderLink)) {
      params['des'] = 'm';
      params['url'] = orderLink;
    } else {
      params['des'] = 'orderlist';
    }
    const uri = 'openapp.jdmobile://virtual?params=' + encodeURIComponent(JSON.stringify(params));
    WindowManager.openExternalUri(uri);
  }

  private showOrdersLoginWeb(): boolean {
    return this.webMounted && this.loginVisible && !this.identityWantsLogin;
  }

  @Builder
  private buildParcelRow(order: JdOrderItem, idx: number) {
    Column({ space: 4 }) {
      Row({ space: 8 }) {
        Stack({ alignContent: Alignment.Center }) {
          Text('驿')
            .fontSize(9)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.dark ? '#B3B3B3' : '#242B37')
        }
        .width(16)
        .height(16)
        .borderRadius(4)
        .border({ width: 1.2, color: this.dark ? '#B3B3B3' : '#242B37' })

        Text(
          (order.station ?? '').length > 0
            ? (order.station ?? '')
            : ((order.name ?? '').length > 0 ? (order.name ?? '') : '京东订单')
        )
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppTheme.ink(this.dark))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Row({ space: 14 }) {
        Row()
          .width(1)
          .height(66)
          .margin({ left: 7 })
          .backgroundColor(this.dark ? '#465164' : AppTheme.divider(this.dark))

        Column({ space: 6 }) {
          Text((order.station ?? '').length > 0 ? (order.station ?? '') : (order.status ?? ''))
            .fontSize(11)
            .fontColor(AppTheme.muted(this.dark))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })

          Row({ space: 10 }) {
            if (JdUrlPolicy.allowedImage(order.image ?? '')) {
              Image(order.image ?? '')
                .width(58)
                .height(58)
                .borderRadius(6)
                .objectFit(ImageFit.Cover)
                .backgroundColor(this.dark ? '#222834' : '#EDF1F7')
            }

            Column({ space: 3 }) {
              Text((order.code ?? '').length > 0 ? (order.code ?? '') : '网页端暂无取件码')
                .fontSize((order.code ?? '').length > 0 ? 20 : 18)
                .fontWeight(FontWeight.Medium)
                .fontColor(AppTheme.ink(this.dark))

              Text((order.name ?? '').length > 0 ? (order.name ?? '') : '京东订单')
                .fontSize(11)
                .fontColor(AppTheme.muted(this.dark))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })

              if ((order.id ?? '').length > 0 || (order.link ?? '').length > 0) {
                Text('在京东 App 查看物流 ›')
                  .fontSize(11)
                  .fontColor(AppTheme.accentText(this.dark))
                  .padding({ top: 2, bottom: 2 })
                  .onClick(() => {
                    this.openJdAppLogistics(order.id ?? '', order.link ?? '');
                  })
              }
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
    .key('jd_parcel_' + idx + '_' + (order.id ?? ''))
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    Stack() {
      // Background / Login Orders WebView
      if (this.webMounted) {
        Web({ src: JdUrlPolicy.ORDERS, controller: this.controller })
          .key('jd_orders_web_' + this.webKey)
          .width('100%')
          .height('100%')
          .backgroundColor(AppTheme.bg(this.dark))
          .visibility(this.showOrdersLoginWeb() ? Visibility.Visible : Visibility.Hidden)
          .javaScriptAccess(true)
          .domStorageAccess(true)
          .fileAccess(false)
          .zoomAccess(false)
          .darkMode(WebDarkMode.Off)
          .javaScriptOnDocumentStart(this.buildDocStartScripts())
          .onControllerAttached(() => {
            this.controllerAttached = true;
          })
          .onLoadIntercept((event) => {
            if (!event) {
              return false;
            }
            return !JdUrlPolicy.allowed(event.data.getRequestUrl());
          })
          .onPageEnd(() => {
            this.sample();
          })
          .onErrorReceive((event) => {
            if (event && event.request.isMainFrame()) {
              this.loading = false;
              this.loginVisible = false;
              this.errorMessage = '京东页面暂时无法连接，请重试。';
              this.isBusyError = false;
              this.checkSettled();
            }
          })
      }

      // Dual-Card ScrollView
      if (!this.showOrdersLoginWeb()) {
        Scroll() {
          Column({ space: 14 }) {
            JdIdentityCard({
              cardBridge: this.identityBridge,
              dark: this.dark,
              onStateChanged: (signed: boolean, isLoading: boolean, wantsLogin: boolean) => {
                const was = this.identitySignedIn;
                this.identitySignedIn = signed;
                this.identityLoading = isLoading;
                this.identityWantsLogin = wantsLogin;
                this.onSessionChanged(this.orderSignedIn || this.identitySignedIn);
                if (!was && signed && this.loginVisible) {
                  this.reloadOrders();
                }
                this.checkSettled();
              }
            })

            if (!this.identityWantsLogin) {
              // Parcels Card
              Column() {
                Row() {
                  Text('待取包裹')
                    .fontSize(16)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(AppTheme.ink(this.dark))
                    .layoutWeight(1)

                  Text(this.loading ? '刷新中' : '刷新')
                    .fontSize(12)
                    .fontColor(this.loading ? AppTheme.muted(this.dark) : AppTheme.accentText(this.dark))
                    .padding({ left: 8, top: 6, bottom: 6 })
                    .enabled(!this.loading)
                    .onClick(() => {
                      if (!this.loading) {
                        this.reloadOrders();
                      }
                    })
                }
                .width('100%')
                .height(53)
                .padding({ left: 14, right: 14 })
                .alignItems(VerticalAlign.Center)

                Divider()
                  .strokeWidth(1)
                  .color(AppTheme.divider(this.dark))

                if (this.loading) {
                  Stack() {
                    PickupLoadingView({
                      dark: this.dark,
                      singleCard: true,
                      animating: !this.prewarmingState && !this.pausedState
                    })
                  }
                  .width('100%')
                  .height(160)
                } else if (this.visibleOrders().length === 0) {
                  Column({ space: 8 }) {
                    Text(this.hasSnapshot ? '暂无待取包裹' : '取件信息暂未更新')
                      .fontSize(14)
                      .fontColor(AppTheme.ink(this.dark))
                      .textAlign(TextAlign.Center)

                    if (this.emptyExplanation().length > 0) {
                      Text(this.emptyExplanation())
                        .fontSize(12)
                        .lineHeight(18)
                        .fontColor(AppTheme.muted(this.dark))
                        .textAlign(TextAlign.Center)
                    }
                  }
                  .width('100%')
                  .constraintSize({ minHeight: 132 })
                  .padding({ left: 20, right: 20, top: 24, bottom: 24 })
                  .justifyContent(FlexAlign.Center)
                  .alignItems(HorizontalAlign.Center)
                } else {
                  Column({ space: 16 }) {
                    ForEach(
                      this.visibleOrders(),
                      (item: JdOrderItem, idx: number) => {
                        this.buildParcelRow(item, idx);
                      },
                      (item: JdOrderItem, idx: number) => (item.id ?? '') + '_' + idx
                    )
                  }
                  .width('100%')
                  .padding({ left: 14, right: 14, top: 14, bottom: 16 })
                }
              }
              .width('100%')
              .backgroundColor(AppTheme.surface(this.dark))
              .borderRadius(16)
              .border({ width: 1, color: AppTheme.border(this.dark) })
              .clip(true)

              if (this.orderSignedIn || this.identitySignedIn) {
                Button('退出登录')
                  .type(ButtonType.Normal)
                  .width(280)
                  .height(44)
                  .margin({ top: 2, bottom: 12 })
                  .borderRadius(10)
                  .fontSize(14)
                  .fontColor(this.dark ? '#BCC6D6' : '#536071')
                  .backgroundColor(Color.Transparent)
                  .border({
                    width: 1,
                    color: this.dark ? '#58657A' : '#B9C3D0'
                  })
                  .onClick(() => {
                    this.onRequestLogout();
                  })
              }
            }
          }
          .width('100%')
          .padding({ left: 10, right: 10, top: 12, bottom: 24 })
          .alignItems(HorizontalAlign.Center)
        }
        .width('100%')
        .height('100%')
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppTheme.bg(this.dark))
  }
}
