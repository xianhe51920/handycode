import { AbilityConstant, Configuration, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { webview } from '@kit.ArkWeb';
import { AppPrefs } from '../common/AppPrefs';
import { PddBundleCache } from '../common/PddBundleCache';
import { WebAssets } from '../common/WebAssets';
import { WindowManager } from '../common/WindowManager';

export default class EntryAbility extends UIAbility {
  onCreate(_want: Want, _launchParam: AbilityConstant.LaunchParam): void {
    try {
      webview.WebviewController.initializeWebEngine();
    } catch (_err) {
      // Safe no-op in non-device environments
    }
    WebAssets.init(this.context);
    AppPrefs.init(this.context);
    PddBundleCache.init(this.context);
    const isDark = this.context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    WindowManager.initContext(this.context, isDark);
    AppStorage.setOrCreate<boolean>('appInForeground', true);
    AppStorage.setOrCreate<boolean>('systemDarkMode', isDark);
  }

  onConfigurationUpdate(newConfig: Configuration): void {
    const isDark = newConfig.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    WindowManager.setSystemDark(isDark);
    AppStorage.setOrCreate<boolean>('systemDarkMode', isDark);
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.getMainWindow().then((win: window.Window) => {
      WindowManager.setMainWindow(win);
      WindowManager.applySystemBars(WindowManager.isSystemDark());
    }).catch(() => {
      // Ignore in headless/previewer environments
    });

    windowStage.loadContent('pages/Index', (_err) => {
      // Content loaded
    });
  }

  onForeground(): void {
    AppStorage.setOrCreate<boolean>('appInForeground', true);
  }

  onBackground(): void {
    WindowManager.restoreBrightness();
    AppStorage.setOrCreate<boolean>('appInForeground', false);
  }

  onWindowStageDestroy(): void {
    WindowManager.restoreBrightness();
  }
}
