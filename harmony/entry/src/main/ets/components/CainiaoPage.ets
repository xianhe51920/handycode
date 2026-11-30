import { webview } from '@kit.ArkWeb';
import { AppTheme } from '../common/AppTheme';
import { PlatformTabBridge } from '../common/PlatformTabBridge';
import { ScanCodeVisibility } from '../common/ScanCodeVisibility';
import { UrlPolicy } from '../common/UrlPolicy';
import { WebAssets } from '../common/WebAssets';
import { PickupLoadingView } from './PickupLoadingView';
import { PlatformIconView } from './PlatformIconView';

interface CainiaoGeometryMsg {
  refresh?: boolean;
}

@Component
export struct CainiaoPage {
  bridge: PlatformTabBridge = new PlatformTabBridge();
  @Prop @Watch('onDarkChanged') dark: boolean = false;
  @Prop @Watch('onLoginRequiredPropChanged') loginRequired: boolean = false;
  onOpenTaobao: () => void = () => {};
  onLoginRequiredDetected: () => void = () => {};
  onSettled: () => void = () => {};

  @State private webMounted: boolean = false;
  @State private webKey: number = 0;
  @State private coverVisible: boolean = true;
  @State private coverAnimating: boolean = false;
  @State private phase: string = 'loading';
  @State private errorMessage: string = '';

  private controller: webview.WebviewController = new webview.WebviewController();
  private controllerAttached: boolean = false;
  private active: boolean = false;
  private prewarming: boolean = false;
  private installed: boolean = false;
  private inspectTimer: number = -1;
  private generation: number = 0;
  private deadlineMs: number = 0;
  private phoneSinceMs: number = 0;
  private bootstrap: string = '';

  aboutToAppear(): void {
    const parts: string[] = [
      WebAssets.readText('official-identity.js'),
      WebAssets.readText('pickup-motion.js'),
      WebAssets.readText('cainiao-layout.js')
    ].filter((s: string) => s.length > 0);
    this.bootstrap = parts.join('\n');

    if (this.loginRequired) {
      this.phase = 'login-required';
      this.coverVisible = false;
      this.coverAnimating = false;
    }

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
    this.stopInspectTimer();
    this.bridge.detach();
  }

  private onDarkChanged(): void {
    if (this.active) {
      this.inspect();
    }
  }

  private onLoginRequiredPropChanged(): void {
    const isNowLoginReq = this.phase === 'login-required';
    if (this.loginRequired === isNowLoginReq) {
      return;
    }
    if (this.loginRequired) {
      const wasActive = this.active;
      this.resetSessionView();
      this.active = wasActive;
      this.phase = 'login-required';
      this.coverVisible = false;
      this.coverAnimating = false;
    } else {
      this.beginLoading();
      if (this.active) {
        this.showPage();
      }
    }
  }

  private showPage(): void {
    this.active = true;
    this.prewarming = false;
    if (this.phase === 'login-required' || this.loginRequired) {
      this.phase = 'login-required';
      this.coverVisible = false;
      this.coverAnimating = false;
      return;
    }
    if (this.bootstrap.length === 0) {
      this.fail('菜鸟页面资源读取失败，请重新安装。');
      return;
    }
    if (!this.webMounted) {
      this.createWeb();
    }
    this.coverAnimating = this.coverVisible;
    this.inspect();
    this.startInspectTimer();
  }

  private prewarmPage(): void {
    if (
      this.active ||
      this.prewarming ||
      this.loginRequired ||
      this.phase === 'login-required' ||
      this.bootstrap.length === 0 ||
      this.webMounted
    ) {
      return;
    }
    this.prewarming = true;
    this.createWeb();
    this.coverAnimating = false;
    this.inspect();
    this.startInspectTimer();
  }

  private pausePage(): void {
    this.active = false;
    this.prewarming = false;
    this.stopInspectTimer();
    this.coverAnimating = false;
  }

  private goBack(): boolean {
    if (!this.webMounted || !this.controllerAttached || this.phase !== 'workflow') {
      return false;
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

  private resetSessionView(): void {
    this.pausePage();
    this.generation += 1;
    this.installed = false;
    this.phoneSinceMs = 0;
    this.phase = 'loading';
    this.errorMessage = '';
    this.controllerAttached = false;
    this.webMounted = false;
    this.coverVisible = true;
  }

  private checkVisibleScanCode(cb: (visible: boolean) => void): void {
    if (!this.webMounted || !this.controllerAttached || this.phase !== 'ready' || this.coverVisible) {
      cb(false);
      return;
    }
    try {
      this.controller.runJavaScript(ScanCodeVisibility.SCRIPT)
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

  private createWeb(): void {
    this.controller = new webview.WebviewController();
    this.controllerAttached = false;
    this.webKey += 1;
    this.beginLoading();
    this.webMounted = true;
  }

  private beginLoading(): void {
    this.phase = 'loading';
    this.installed = false;
    this.phoneSinceMs = 0;
    this.deadlineMs = Date.now() + 18000;
    this.errorMessage = '';
    this.coverVisible = true;
    this.coverAnimating = this.active;
  }

  private fail(message: string): void {
    this.phase = 'error';
    this.stopInspectTimer();
    this.coverVisible = false;
    this.coverAnimating = false;
    this.errorMessage = message;
    if (this.prewarming && !this.active) {
      this.pausePage();
    }
    this.onSettled();
  }

  private reload(): void {
    if (this.webMounted && this.controllerAttached) {
      this.beginLoading();
      try {
        this.controller.loadUrl(UrlPolicy.CAINIAO_ENTRY);
      } catch (_err) {
        this.createWeb();
      }
    } else {
      this.showPage();
    }
  }

  private startInspectTimer(): void {
    this.stopInspectTimer();
    this.inspectTimer = setInterval(() => {
      this.inspect();
    }, 450);
  }

  private stopInspectTimer(): void {
    if (this.inspectTimer !== -1) {
      clearInterval(this.inspectTimer);
      this.inspectTimer = -1;
    }
  }

  private revealPhase(next: string): void {
    this.phase = next;
    this.coverVisible = false;
    this.coverAnimating = false;
    this.errorMessage = '';
    if (this.prewarming && !this.active) {
      this.pausePage();
    }
    this.onSettled();
  }

  private triggerLoginRequired(): void {
    const wasActive = this.active;
    this.resetSessionView();
    this.active = wasActive;
    this.phase = 'login-required';
    this.coverVisible = false;
    this.coverAnimating = false;
    this.onLoginRequiredDetected();
    this.onSettled();
  }

  private inspect(): void {
    if (
      (!this.active && !this.prewarming) ||
      !this.webMounted ||
      !this.controllerAttached ||
      this.phase === 'login-required' ||
      this.bootstrap.length === 0
    ) {
      return;
    }
    if (this.phase === 'loading' && Date.now() > this.deadlineMs) {
      this.fail('菜鸟身份码加载超时，请重试。');
      return;
    }
    let currentUrl = '';
    try {
      currentUrl = this.controller.getUrl();
    } catch (_err) {
      return;
    }
    if (UrlPolicy.isCainiaoLoginPage(currentUrl)) {
      this.triggerLoginRequired();
      return;
    }
    if (!UrlPolicy.isCainiaoEntry(currentUrl)) {
      if (UrlPolicy.isAllowed(currentUrl) && this.phase !== 'error') {
        this.revealPhase('workflow');
      }
      return;
    }

    const updateCall =
      'window.HandyCodeCainiaoLayout ? window.HandyCodeCainiaoLayout.update(' +
      (this.dark ? 'true' : 'false') +
      ", false) : 'install'";
    const script = this.installed ? updateCall : this.bootstrap + '\n;' + updateCall;
    const expectedGen = this.generation;
    try {
      this.controller.runJavaScript(script)
        .then((raw: string) => {
          if (this.generation !== expectedGen) {
            return;
          }
          const status = WebAssets.unwrapJsString(raw);
          if (status.length === 0) {
            return;
          }
          this.installed = status !== 'install';
          if (!this.active && !this.prewarming) {
            return;
          }
          if (status === 'login') {
            this.triggerLoginRequired();
          } else if (status === 'ready') {
            this.phoneSinceMs = 0;
            this.revealPhase('ready');
          } else if (status === 'workflow') {
            this.phoneSinceMs = 0;
            this.revealPhase('workflow');
          } else if (status === 'phone') {
            const now = Date.now();
            if (this.phoneSinceMs === 0) {
              this.phoneSinceMs = now;
            }
            if (now - this.phoneSinceMs >= 1000) {
              this.revealPhase('workflow');
            }
          } else {
            this.phoneSinceMs = 0;
          }
        })
        .catch(() => {
          // Ignore transient JS evaluation errors during navigation
        });
    } catch (_err) {
      // Ignore unattached controller errors
    }
  }

  build() {
    Stack() {
      if (this.webMounted) {
        Web({ src: UrlPolicy.CAINIAO_ENTRY, controller: this.controller })
          .key('cainiao_web_' + this.webKey)
          .width('100%')
          .height('100%')
          .backgroundColor(Color.Transparent)
          .javaScriptAccess(true)
          .domStorageAccess(true)
          .fileAccess(false)
          .zoomAccess(false)
          .darkMode(WebDarkMode.Off)
          .onControllerAttached(() => {
            this.controllerAttached = true;
          })
          .onLoadIntercept((event) => {
            if (!event) {
              return false;
            }
            const target = event.data.getRequestUrl();
            if (UrlPolicy.isCainiaoLoginPage(target)) {
              this.triggerLoginRequired();
              return true;
            }
            return !UrlPolicy.isAllowed(target);
          })
          .onPageBegin(() => {
            this.generation += 1;
            this.beginLoading();
          })
          .onPageEnd(() => {
            this.inspect();
          })
          .onErrorReceive((event) => {
            if (event && event.request.isMainFrame()) {
              this.fail('菜鸟页面暂时无法连接，请重试。');
            }
          })
          .onConsole((event) => {
            if (!event) {
              return false;
            }
            const text = event.message.getMessage();
            const prefix = '__HANDYCODE_CAINIAO_GEOMETRY__:';
            if (text.startsWith(prefix)) {
              try {
                const msg = JSON.parse(text.slice(prefix.length)) as CainiaoGeometryMsg;
                if (msg.refresh === true) {
                  this.beginLoading();
                }
              } catch (_err) {
                // Ignore malformed geometry JSON
              }
            }
            return false;
          })
      }

      if (this.coverVisible) {
        PickupLoadingView({
          dark: this.dark,
          singleCard: true,
          animating: this.coverAnimating
        })
      }

      if (this.phase === 'error') {
        Column({ space: 16 }) {
          Text(this.errorMessage)
            .fontSize(14)
            .fontColor(AppTheme.ink(this.dark))
            .textAlign(TextAlign.Center)
            .padding({ left: 24, right: 24 })

          Button('重新打开网页')
            .type(ButtonType.Normal)
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(AppTheme.accentText(this.dark))
            .backgroundColor(Color.Transparent)
            .height(40)
            .onClick(() => {
              this.reload();
            })
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .backgroundColor(AppTheme.bg(this.dark))
      }

      if (this.phase === 'login-required') {
        Column() {
          PlatformIconView({ index: 0, iconSize: 88, cornerRadiusVp: 18 })
          Text('如果需要使用菜鸟身份码，\n请先登录淘宝')
            .fontSize(16)
            .lineHeight(24)
            .fontColor(AppTheme.ink(this.dark))
            .textAlign(TextAlign.Center)
            .margin({ top: 20, bottom: 28 })
          Button('前往淘宝登录')
            .type(ButtonType.Normal)
            .width('100%')
            .height(48)
            .borderRadius(8)
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .backgroundColor(AppTheme.cainiaoButton(this.dark))
            .onClick(() => {
              this.onOpenTaobao();
            })
        }
        .width('100%')
        .height('100%')
        .padding({ left: 28, right: 28 })
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .backgroundColor(AppTheme.bg(this.dark))
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppTheme.bg(this.dark))
  }
}
