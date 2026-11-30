import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';

export class WebAssets {
  private static textCache: Map<string, string> = new Map<string, string>();
  private static appContext: common.Context | null = null;

  private static readonly PRELOAD_FILES: string[] = [
    'official-identity.js',
    'taobao-login-chrome.js',
    'phone-theme.js',
    'login-ready.js',
    'taobao.html',
    'refresh-controller.js',
    'pickup-motion.js',
    'login-agreements.js',
    'taobao-login-theme.js',
    'cainiao-layout.js',
    'pdd-same-origin.js',
    'pdd-section-refresh.js',
    'pdd-layout.js',
    'pdd-login-client.js',
    'pdd-login-notice.js',
    'jd-orders.js',
    'jd-identity.js',
    'jd-login-theme.js'
  ];

  static init(context: common.Context): void {
    WebAssets.appContext = context;
    for (let i = 0; i < WebAssets.PRELOAD_FILES.length; i++) {
      WebAssets.readText(WebAssets.PRELOAD_FILES[i]);
    }
  }

  static readText(fileName: string): string {
    const cached = WebAssets.textCache.get(fileName);
    if (cached !== undefined) {
      return cached;
    }
    const ctx = WebAssets.appContext;
    if (ctx === null) {
      return '';
    }
    try {
      const bytes = ctx.resourceManager.getRawFileContentSync('assets/' + fileName);
      const decoder = util.TextDecoder.create('utf-8', { ignoreBOM: true });
      const text = decoder.decodeToString(bytes);
      WebAssets.textCache.set(fileName, text);
      return text;
    } catch (_err) {
      return '';
    }
  }

  /** Unwraps ArkWeb runJavaScript JSON-encoded string/boolean/object results safely. */
  static unwrapJsString(raw: string | null | undefined): string {
    if (raw === null || raw === undefined || raw === 'null' || raw === 'undefined') {
      return '';
    }
    if (raw.length >= 2 && raw.startsWith('"') && raw.endsWith('"')) {
      try {
        const parsed: Object = JSON.parse(raw);
        if (typeof parsed === 'string') {
          return parsed;
        }
      } catch (_err) {
        return raw.slice(1, raw.length - 1);
      }
    }
    return raw;
  }

  static unwrapJsBool(raw: string | null | undefined): boolean {
    return raw === 'true' || WebAssets.unwrapJsString(raw) === 'true';
  }
}
