import { AppPrefs } from '../common/AppPrefs';
import { AppTheme, AppThemeMode } from '../common/AppTheme';
import { PlatformTabBridge } from '../common/PlatformTabBridge';
import { SiteDataClearer } from '../common/SiteDataClearer';
import { SwitchMotion } from '../common/SwitchMotion';
import { UrlPolicy } from '../common/UrlPolicy';
import { WindowManager } from '../common/WindowManager';
import { CainiaoPage } from '../components/CainiaoPage';
import { JdPage } from '../components/JdPage';
import { LiquidGlassBar } from '../components/LiquidGlassBar';
import { PddPage } from '../components/PddPage';
import { PlatformIconView } from '../components/PlatformIconView';
import { TaobaoPage } from '../components/TaobaoPage';
import { ThemeToggle } from '../components/ThemeToggle';

@Entry
@Component
struct Index {
  private static readonly TAB_NAMES: string[] = ['菜鸟', '淘宝', '拼多多', '京东'];
  private static readonly TAB_KEYS: string[] = ['cainiao', 'taobao', 'pinduoduo', 'jd'];
  private static readonly PREWARM_FALLBACK_MS: number = 2400;
  private static readonly PREWARM_STAGGER_MS: number = 800;

  @StorageProp('appInForeground') @Watch('onAppForegroundChanged') appInForeground: boolean = true;
  @StorageProp('systemDarkMode') @Watch('onSystemDarkChanged') systemDarkMode: boolean = false;

  @State private dark: boolean = false;
  @State private selected: number = 1;
  @State private motionPos: number = 1;
  @State private viewportWidth: number = 360;
  @State private opened: boolean[] = [false, false, false, false];
  @State private taobaoLoginRequired: boolean = false;

  private readonly cainiaoBridge: PlatformTabBridge = new PlatformTabBridge();
  private readonly taobaoBridge: PlatformTabBridge = new PlatformTabBridge();
  private readonly pddBridge: PlatformTabBridge = new PlatformTabBridge();
  private readonly jdBridge: PlatformTabBridge = new PlatformTabBridge();

  private switchMotion: SwitchMotion = new SwitchMotion(1, 4);
  private signedIn: boolean[] = [false, false, false, false];
  private dragStartPos: number = 1;
  private pageDragging: boolean = false;
  private animTimer: number = -1;
  private scanTimer: number = -1;
  private prewarmTimer: number = -1;
  private prewarmArmed: boolean = false;

  aboutToAppear(): void {
    this.loadInitialPreferences();
    WindowManager.applySystemBars(this.dark);
    this.completeSelection(this.selected);
  }

  aboutToDisappear(): void {
    this.cancelAnimation();
    this.stopScanTimer();
    this.stopPrewarmTimer();
    WindowManager.restoreBrightness();
  }

  onBackPress(): boolean {
    return this.bridgeFor(this.selected).goBack();
  }

  private bridgeFor(index: number): PlatformTabBridge {
    if (index === 0) {
      return this.cainiaoBridge;
    }
    if (index === 1) {
      return this.taobaoBridge;
    }
    if (index === 2) {
      return this.pddBridge;
    }
    return this.jdBridge;
  }

  private loadInitialPreferences(): void {
    this.detectAppUpgrade();
    this.taobaoLoginRequired = AppPrefs.getBool(AppPrefs.KEY_TAOBAO_LOGIN_REQUIRED, false);

    const storedTheme = AppPrefs.getNumber(AppPrefs.KEY_THEME_MODE, AppThemeMode.FOLLOW_SYSTEM);
    if (storedTheme === AppThemeMode.DARK) {
      this.dark = true;
    } else if (storedTheme === AppThemeMode.LIGHT) {
      this.dark = false;
    } else {
      this.dark = WindowManager.isSystemDark();
    }

    const savedTab = AppPrefs.getString(AppPrefs.KEY_LAST_TAB, 'taobao');
    const foundIdx = Index.TAB_KEYS.indexOf(savedTab);
    this.selected = foundIdx >= 0 ? foundIdx : 1;
    this.switchMotion = new SwitchMotion(this.selected, 4);
    this.motionPos = this.switchMotion.position;
  }

  private detectAppUpgrade(): void {
    const currentStamp = WindowManager.getAppBuildStamp();
    const prevStamp = AppPrefs.getString(AppPrefs.KEY_APP_BUILD_STAMP, '');
    if (prevStamp.length > 0 && prevStamp !== currentStamp) {
      SiteDataClearer.shared.clearHttpCache();
      this.taobaoBridge.markUpgradeFreshLoad();
      AppPrefs.putBool(AppPrefs.KEY_TAOBAO_LOGIN_REQUIRED, false);
    }
    AppPrefs.putString(AppPrefs.KEY_APP_BUILD_STAMP, currentStamp);
  }

  private onSystemDarkChanged(): void {
    const storedTheme = AppPrefs.getNumber(AppPrefs.KEY_THEME_MODE, AppThemeMode.FOLLOW_SYSTEM);
    if (storedTheme === AppThemeMode.FOLLOW_SYSTEM) {
      this.dark = this.systemDarkMode;
      WindowManager.applySystemBars(this.dark);
    }
  }

  private onAppForegroundChanged(): void {
    if (!this.appInForeground) {
      WindowManager.restoreBrightness();
      this.stopPrewarmTimer();
      this.cainiaoBridge.pause();
      this.taobaoBridge.pause();
      this.pddBridge.pause();
      this.jdBridge.pause();
    } else {
      if (!SiteDataClearer.shared.isBusy) {
        this.bridgeFor(this.selected).show();
        if (!this.prewarmArmed) {
          this.armPrewarmFallback();
        } else {
          this.stopPrewarmTimer();
          this.prewarmTimer = setTimeout(() => {
            this.prewarmNextTab();
          }, Index.PREWARM_STAGGER_MS);
        }
      }
      this.pollScanBrightness();
    }
  }

  private setTaobaoSignedIn(signed: boolean): void {
    this.signedIn[1] = signed;
    const required = !signed;
    if (this.taobaoLoginRequired !== required) {
      this.taobaoLoginRequired = required;
      AppPrefs.putBool(AppPrefs.KEY_TAOBAO_LOGIN_REQUIRED, required);
    }
  }

  private selectPage(index: number): void {
    if (SiteDataClearer.shared.isBusy) {
      return;
    }
    const target = Math.max(0, Math.min(3, index));
    this.animateSwitch(target);
  }

  private cancelAnimation(): void {
    if (this.animTimer !== -1) {
      clearInterval(this.animTimer);
      this.animTimer = -1;
    }
  }

  private animateSwitch(target: number): void {
    this.cancelAnimation();
    this.pageDragging = false;
    if (Math.abs(this.switchMotion.position - target) < 0.001) {
      this.completeSelection(target);
      return;
    }
    const startPos = this.switchMotion.position;
    const durationMs = Math.max(80, SwitchMotion.durationMs(target - startPos));
    const startTime = Date.now();
    WindowManager.restoreBrightness();

    this.animTimer = setInterval(() => {
      const elapsed = Date.now() - startTime;
      const progress = Math.min(1.0, elapsed / durationMs);
      const eased = 1.0 - Math.pow(1.0 - progress, 3.0);
      this.switchMotion.setPosition(startPos + (target - startPos) * eased);
      this.motionPos = this.switchMotion.position;
      if (progress >= 1.0) {
        this.cancelAnimation();
        this.completeSelection(target);
      }
    }, 16);
  }

  private markTabOpened(index: number, isOpen: boolean): void {
    const next: boolean[] = [this.opened[0], this.opened[1], this.opened[2], this.opened[3]];
    next[index] = isOpen;
    this.opened = next;
  }

  private completeSelection(target: number): void {
    this.selected = target;
    AppPrefs.putString(AppPrefs.KEY_LAST_TAB, Index.TAB_KEYS[target]);
    this.switchMotion.commit(target);
    this.motionPos = this.switchMotion.position;

    for (let i = 0; i < 4; i++) {
      if (i !== target) {
        this.bridgeFor(i).pause();
      }
    }
    this.markTabOpened(target, true);
    this.bridgeFor(target).show();
    this.armPrewarmFallback();
    this.scheduleScanCheck();
  }

  private armPrewarmFallback(): void {
    if (this.prewarmArmed || SiteDataClearer.shared.isBusy) {
      return;
    }
    this.prewarmArmed = true;
    this.stopPrewarmTimer();
    this.prewarmTimer = setTimeout(() => {
      this.prewarmNextTab();
    }, Index.PREWARM_FALLBACK_MS);
  }

  private onTabSettled(tab: number): void {
    if (tab !== this.selected || SiteDataClearer.shared.isBusy || !this.appInForeground) {
      return;
    }
    this.prewarmArmed = true;
    this.stopPrewarmTimer();
    this.prewarmTimer = setTimeout(() => {
      this.prewarmNextTab();
    }, 150);
  }

  private prewarmNextTab(): void {
    if (SiteDataClearer.shared.isBusy || !this.appInForeground) {
      return;
    }
    const order: number[] = [1, 2, 0, 3];
    for (let k = 0; k < order.length; k++) {
      const tab = order[k];
      if (tab === this.selected || this.opened[tab]) {
        continue;
      }
      if ((tab === 0 || tab === 1) && this.taobaoLoginRequired) {
        continue;
      }
      this.markTabOpened(tab, true);
      this.bridgeFor(tab).prewarm();
      this.stopPrewarmTimer();
      this.prewarmTimer = setTimeout(() => {
        this.prewarmNextTab();
      }, Index.PREWARM_STAGGER_MS);
      return;
    }
  }

  private stopPrewarmTimer(): void {
    if (this.prewarmTimer !== -1) {
      clearTimeout(this.prewarmTimer);
      this.prewarmTimer = -1;
    }
  }

  private scheduleScanCheck(): void {
    this.stopScanTimer();
    this.scanTimer = setInterval(() => {
      this.pollScanBrightness();
    }, 700);
  }

  private stopScanTimer(): void {
    if (this.scanTimer !== -1) {
      clearInterval(this.scanTimer);
      this.scanTimer = -1;
    }
  }

  private pollScanBrightness(): void {
    if (!this.appInForeground || this.pageDragging || this.animTimer !== -1) {
      WindowManager.restoreBrightness();
      return;
    }
    this.bridgeFor(this.selected).checkVisibleScanCode((visible: boolean) => {
      if (visible) {
        WindowManager.boostBrightness();
      } else {
        WindowManager.restoreBrightness();
      }
    });
  }

  private confirmLogout(page: number): void {
    if (SiteDataClearer.shared.isBusy) {
      return;
    }
    const name = Index.TAB_NAMES[page];
    this.getUIContext().showAlertDialog({
      title: '退出' + name + '登录？',
      message: '只清除当前平台在应用内的登录态，不影响其他平台。',
      autoCancel: true,
      alignment: DialogAlignment.Center,
      primaryButton: {
        value: '取消',
        fontColor: AppTheme.muted(this.dark),
        action: () => {}
      },
      secondaryButton: {
        value: '退出登录',
        fontColor: '#D93829',
        action: () => {
          this.stopPrewarmTimer();
          this.prewarmArmed = false;
          this.markTabOpened(page, false);
          this.signedIn[page] = false;
          SiteDataClearer.shared.clear(page).then(() => {
            if (page === 1) {
              this.markTabOpened(0, false);
              this.setTaobaoSignedIn(false);
              this.taobaoBridge.reset();
              if (this.selected === 1) {
                this.markTabOpened(1, true);
                this.taobaoBridge.show();
              }
            } else if (page === 2) {
              this.pddBridge.reset();
              if (this.selected === 2) {
                this.markTabOpened(2, true);
                this.pddBridge.show();
              }
            } else if (page === 3) {
              this.jdBridge.reset();
              if (this.selected === 3) {
                this.markTabOpened(3, true);
                this.jdBridge.show();
              }
            }
          });
        }
      }
    });
  }

  private confirmResetTaobaoSiteData(): void {
    if (SiteDataClearer.shared.isBusy) {
      return;
    }
    this.getUIContext().showAlertDialog({
      title: '重置淘宝登录态？',
      message: '只清除应用内淘宝和菜鸟的站点缓存与登录态，不影响拼多多和京东。清除后将自动重新加载淘宝页面。',
      autoCancel: true,
      alignment: DialogAlignment.Center,
      primaryButton: {
        value: '取消',
        fontColor: AppTheme.muted(this.dark),
        action: () => {}
      },
      secondaryButton: {
        value: '清除并重试',
        fontColor: '#D93829',
        action: () => {
          this.stopPrewarmTimer();
          this.prewarmArmed = false;
          this.markTabOpened(1, false);
          this.markTabOpened(0, false);
          this.setTaobaoSignedIn(false);
          this.taobaoBridge.markUpgradeFreshLoad();
          SiteDataClearer.shared.clear(1).then(() => {
            this.taobaoBridge.reset();
            if (this.selected === 1) {
              this.markTabOpened(1, true);
              this.taobaoBridge.show();
            }
          });
        }
      }
    });
  }

  private isPageVisible(index: number): boolean {
    const moving =
      this.pageDragging || this.animTimer !== -1 || Math.abs(this.motionPos - Math.round(this.motionPos)) > 0.001;
    const nearest = Math.round(this.motionPos);
    return this.opened[index] || (moving && Math.abs(index - this.motionPos) <= 1.25) || index === nearest;
  }

  private pageOffsetX(index: number): number {
    return (index - this.motionPos) * this.viewportWidth;
  }

  private titleOffsetY(index: number): number {
    return (index - this.motionPos) * 40;
  }

  private titleOpacity(index: number): number {
    return Math.max(0, 1 - Math.abs(index - this.motionPos));
  }

  build() {
    Column() {
      // Top Header
      Row() {
        Stack({ alignContent: Alignment.Start }) {
          ForEach(
            Index.TAB_NAMES,
            (name: string, idx: number) => {
              Row({ space: 10 }) {
                PlatformIconView({ index: idx, iconSize: 28, cornerRadiusVp: 6 })
                Text(name)
                  .fontSize(20)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(AppTheme.ink(this.dark))
              }
              .height(40)
              .alignItems(VerticalAlign.Center)
              .translate({ y: this.titleOffsetY(idx) })
              .opacity(this.titleOpacity(idx))
            },
            (name: string) => name
          )
        }
        .height(40)
        .layoutWeight(1)
        .clip(true)

        ThemeToggle({
          dark: this.dark,
          onToggle: (nextDark: boolean) => {
            this.dark = nextDark;
            AppPrefs.putNumber(
              AppPrefs.KEY_THEME_MODE,
              nextDark ? AppThemeMode.DARK : AppThemeMode.LIGHT
            );
            WindowManager.applySystemBars(nextDark);
          }
        })
      }
      .width('100%')
      .height(56)
      .padding({ left: 16, right: 12 })
      .backgroundColor(AppTheme.bg(this.dark))
      .alignItems(VerticalAlign.Center)

      // Four-Platform Viewport
      Stack() {
        Column() {
          CainiaoPage({
            bridge: this.cainiaoBridge,
            dark: this.dark,
            loginRequired: this.taobaoLoginRequired,
            onOpenTaobao: () => {
              this.selectPage(1);
            },
            onLoginRequiredDetected: () => {
              this.setTaobaoSignedIn(false);
            },
            onSettled: () => {
              this.onTabSettled(0);
            }
          })
        }
        .width('100%')
        .height('100%')
        .translate({ x: this.pageOffsetX(0) })
        .visibility(this.isPageVisible(0) ? Visibility.Visible : Visibility.Hidden)

        Column() {
          TaobaoPage({
            bridge: this.taobaoBridge,
            dark: this.dark,
            assumeLoggedOut: this.taobaoLoginRequired,
            appInForeground: this.appInForeground,
            onSessionChanged: (signed: boolean) => {
              this.setTaobaoSignedIn(signed);
            },
            onRequestLogout: () => {
              this.confirmLogout(1);
            },
            onRequestResetSite: () => {
              this.confirmResetTaobaoSiteData();
            },
            onOpenTaobaoApp: () => {
              WindowManager.openExternalUri(UrlPolicy.TAOBAO_ENTRY);
            },
            onSettled: () => {
              this.onTabSettled(1);
            }
          })
        }
        .width('100%')
        .height('100%')
        .translate({ x: this.pageOffsetX(1) })
        .visibility(this.isPageVisible(1) ? Visibility.Visible : Visibility.Hidden)

        Column() {
          PddPage({
            bridge: this.pddBridge,
            dark: this.dark,
            onOpenClient: () => {
              WindowManager.openExternalUri(UrlPolicy.PDD_IDENTITY_APP_LINK);
            },
            onSessionChanged: (signed: boolean) => {
              this.signedIn[2] = signed;
            },
            onRequestLogout: () => {
              this.confirmLogout(2);
            },
            onSettled: () => {
              this.onTabSettled(2);
            }
          })
        }
        .width('100%')
        .height('100%')
        .translate({ x: this.pageOffsetX(2) })
        .visibility(this.isPageVisible(2) ? Visibility.Visible : Visibility.Hidden)

        Column() {
          JdPage({
            bridge: this.jdBridge,
            dark: this.dark,
            onSessionChanged: (signed: boolean) => {
              this.signedIn[3] = signed;
            },
            onRequestLogout: () => {
              this.confirmLogout(3);
            },
            onSettled: () => {
              this.onTabSettled(3);
            }
          })
        }
        .width('100%')
        .height('100%')
        .translate({ x: this.pageOffsetX(3) })
        .visibility(this.isPageVisible(3) ? Visibility.Visible : Visibility.Hidden)
      }
      .width('100%')
      .layoutWeight(1)
      .clip(true)
      .onAreaChange((_oldVal: Area, newVal: Area) => {
        const w = Number(newVal.width);
        if (w > 80) {
          this.viewportWidth = w;
        }
      })
      .gesture(
        PanGesture({ direction: PanDirection.Horizontal, distance: 12 })
          .onActionStart(() => {
            if (SiteDataClearer.shared.isBusy) {
              return;
            }
            this.cancelAnimation();
            this.pageDragging = true;
            this.dragStartPos = this.switchMotion.position;
            WindowManager.restoreBrightness();
          })
          .onActionUpdate((event: GestureEvent) => {
            if (!this.pageDragging) {
              return;
            }
            this.switchMotion.drag(this.dragStartPos, event.offsetX, this.viewportWidth);
            this.motionPos = this.switchMotion.position;
          })
          .onActionEnd((event: GestureEvent) => {
            if (!this.pageDragging) {
              return;
            }
            this.pageDragging = false;
            const target = this.switchMotion.targetWithVelocity(false, event.velocityX, event.offsetX);
            this.animateSwitch(target);
          })
          .onActionCancel(() => {
            if (!this.pageDragging) {
              return;
            }
            this.pageDragging = false;
            const target = this.switchMotion.target(true);
            this.animateSwitch(target);
          })
      )

      // Bottom Liquid Glass Bar
      LiquidGlassBar({
        dark: this.dark,
        scrollPosition: this.motionPos,
        selected: this.selected,
        onSelect: (idx: number) => {
          this.selectPage(idx);
        },
        onScrubBegan: () => {
          if (SiteDataClearer.shared.isBusy) {
            return;
          }
          this.cancelAnimation();
          this.pageDragging = true;
          this.dragStartPos = this.switchMotion.position;
          WindowManager.restoreBrightness();
        },
        onScrubChanged: (deltaVp: number, slotSpanVp: number) => {
          if (!this.pageDragging) {
            return;
          }
          this.switchMotion.scrub(this.dragStartPos, deltaVp, slotSpanVp);
          this.motionPos = this.switchMotion.position;
        },
        onScrubEnded: (velocityVp: number, deltaVp: number, cancelled: boolean) => {
          if (!this.pageDragging) {
            return;
          }
          this.pageDragging = false;
          const target = this.switchMotion.targetWithVelocity(cancelled, -velocityVp, -deltaVp);
          this.animateSwitch(target);
        }
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppTheme.bg(this.dark))
  }
}
