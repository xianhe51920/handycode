import { bundleManager, common, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { AppTheme } from './AppTheme';

export class WindowManager {
  private static abilityContext: common.UIAbilityContext | null = null;
  private static mainWindow: window.Window | null = null;
  private static systemDark: boolean = false;
  private static boosted: boolean = false;

  static initContext(context: common.UIAbilityContext, isSystemDark: boolean): void {
    WindowManager.abilityContext = context;
    WindowManager.systemDark = isSystemDark;
  }

  static setSystemDark(isDark: boolean): void {
    WindowManager.systemDark = isDark;
  }

  static isSystemDark(): boolean {
    return WindowManager.systemDark;
  }

  static setMainWindow(win: window.Window): void {
    WindowManager.mainWindow = win;
  }

  static getAppBuildStamp(): string {
    try {
      const info = bundleManager.getBundleInfoForSelfSync(
        bundleManager.BundleFlag.GET_BUNDLE_INFO_WITH_APPLICATION
      );
      return info.versionName + '-' + info.versionCode + '-' + info.updateTime;
    } catch (_err) {
      return '0.8.7-41';
    }
  }

  static applySystemBars(dark: boolean): void {
    const win = WindowManager.mainWindow;
    if (win === null) {
      return;
    }
    const bg = AppTheme.bg(dark);
    const content = dark ? '#ECEFF4' : '#242B37';
    try {
      win.setWindowBackgroundColor(bg);
      win.setWindowSystemBarProperties({
        statusBarColor: bg,
        statusBarContentColor: content,
        navigationBarColor: bg,
        navigationBarContentColor: content
      });
    } catch (_err) {
      // Ignore window system bar property errors in preview/test environments
    }
  }

  static boostBrightness(): void {
    if (WindowManager.boosted || WindowManager.mainWindow === null) {
      return;
    }
    WindowManager.boosted = true;
    try {
      WindowManager.mainWindow.setWindowBrightness(1.0);
    } catch (_err) {
      // Ignore brightness errors
    }
  }

  static restoreBrightness(): void {
    if (!WindowManager.boosted || WindowManager.mainWindow === null) {
      return;
    }
    WindowManager.boosted = false;
    try {
      WindowManager.mainWindow.setWindowBrightness(-1.0);
    } catch (_err) {
      // Ignore brightness restore errors
    }
  }

  static openExternalUri(uri: string): void {
    const ctx = WindowManager.abilityContext;
    if (ctx === null || uri.length === 0) {
      return;
    }
    const want: Want = {
      action: 'ohos.want.action.viewData',
      uri: uri
    };
    ctx.startAbility(want).catch(() => {
      // Target client app not installed or declined
    });
  }
}
