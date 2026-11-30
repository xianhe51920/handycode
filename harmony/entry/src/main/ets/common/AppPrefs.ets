import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';

export class AppPrefs {
  static readonly STORE_NAME: string = 'handycode_prefs';
  static readonly KEY_THEME_MODE: string = 'theme_mode';
  static readonly KEY_LAST_TAB: string = 'last_tab';
  static readonly KEY_APP_BUILD_STAMP: string = 'app_build_stamp';
  static readonly KEY_TAOBAO_LOGIN_REQUIRED: string = 'taobao_login_required';

  private static store: preferences.Preferences | null = null;

  static init(context: common.Context): void {
    try {
      AppPrefs.store = preferences.getPreferencesSync(context, { name: AppPrefs.STORE_NAME });
    } catch (_err) {
      AppPrefs.store = null;
    }
  }

  static getNumber(key: string, fallback: number): number {
    if (AppPrefs.store === null) {
      return fallback;
    }
    try {
      const val = AppPrefs.store.getSync(key, fallback);
      return typeof val === 'number' ? val : fallback;
    } catch (_err) {
      return fallback;
    }
  }

  static putNumber(key: string, value: number): void {
    if (AppPrefs.store === null) {
      return;
    }
    try {
      AppPrefs.store.putSync(key, value);
      AppPrefs.store.flush();
    } catch (_err) {
      // Ignore storage write errors
    }
  }

  static getString(key: string, fallback: string): string {
    if (AppPrefs.store === null) {
      return fallback;
    }
    try {
      const val = AppPrefs.store.getSync(key, fallback);
      return typeof val === 'string' ? val : fallback;
    } catch (_err) {
      return fallback;
    }
  }

  static putString(key: string, value: string): void {
    if (AppPrefs.store === null) {
      return;
    }
    try {
      AppPrefs.store.putSync(key, value);
      AppPrefs.store.flush();
    } catch (_err) {
      // Ignore storage write errors
    }
  }

  static getBool(key: string, fallback: boolean): boolean {
    if (AppPrefs.store === null) {
      return fallback;
    }
    try {
      const val = AppPrefs.store.getSync(key, fallback);
      return typeof val === 'boolean' ? val : fallback;
    } catch (_err) {
      return fallback;
    }
  }

  static putBool(key: string, value: boolean): void {
    if (AppPrefs.store === null) {
      return;
    }
    try {
      AppPrefs.store.putSync(key, value);
      AppPrefs.store.flush();
    } catch (_err) {
      // Ignore storage write errors
    }
  }
}
