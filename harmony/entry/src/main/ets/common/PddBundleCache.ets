import { common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { http } from '@kit.NetworkKit';
import { util } from '@kit.ArkTS';
import { PddBundleAdapter } from './PddBundleAdapter';
import { UrlPolicy } from './UrlPolicy';

interface CachedBundle {
  readonly data: string | ArrayBuffer;
  readonly mimeType: string;
}

export class PddBundleCache {
  private static cacheDir: string = '';
  private static memoryCache: Map<string, CachedBundle> = new Map<string, CachedBundle>();

  static init(context: common.Context): void {
    const dir = context.cacheDir + '/pdd_bundles_v' + PddBundleAdapter.VERSION;
    PddBundleCache.cacheDir = dir;
    try {
      if (!fs.accessSync(dir)) {
        fs.mkdirSync(dir, true);
      }
    } catch (_err) {
      // Ignore directory init errors
    }
  }

  static clearAll(): void {
    PddBundleCache.memoryCache.clear();
    if (PddBundleCache.cacheDir.length === 0) {
      return;
    }
    try {
      const files = fs.listFileSync(PddBundleCache.cacheDir);
      for (let i = 0; i < files.length; i++) {
        fs.unlinkSync(PddBundleCache.cacheDir + '/' + files[i]);
      }
    } catch (_err) {
      // Ignore cache cleanup errors
    }
  }

  static intercept(url: string): WebResourceResponse | null {
    const isNumericChunk = UrlPolicy.isPddNumericChunk(url);
    const isImmutableStatic = !isNumericChunk && UrlPolicy.isPddImmutableStaticAsset(url);
    if (!isNumericChunk && !isImmutableStatic) {
      return null;
    }
    const mimeType = url.endsWith('.css') ? 'text/css' : 'application/javascript';
    const key = PddBundleCache.cacheKey(url);
    const mem = PddBundleCache.memoryCache.get(key);
    if (mem !== undefined) {
      return PddBundleCache.buildReadyResponse(mem.data, mem.mimeType);
    }
    const diskText = PddBundleCache.readDiskText(key);
    if (diskText !== null) {
      PddBundleCache.storeMemory(key, { data: diskText, mimeType: mimeType });
      return PddBundleCache.buildReadyResponse(diskText, mimeType);
    }

    if (!isNumericChunk) {
      PddBundleCache.prefetchStaticAsync(url, key, mimeType);
      return null;
    }

    const response = new WebResourceResponse();
    response.setResponseIsReady(false);
    PddBundleCache.fetchAndPatchNumericAsync(url, key, mimeType, response);
    return response;
  }

  private static buildReadyResponse(data: string | ArrayBuffer, mimeType: string): WebResourceResponse {
    const response = new WebResourceResponse();
    response.setResponseData(data);
    response.setResponseEncoding('utf-8');
    response.setResponseMimeType(mimeType);
    response.setResponseCode(200);
    response.setReasonMessage('OK');
    response.setResponseHeader([
      { headerKey: 'Cache-Control', headerValue: 'public, max-age=31536000, immutable' },
      { headerKey: 'Access-Control-Allow-Origin', headerValue: 'https://m.pinduoduo.net' }
    ]);
    response.setResponseIsReady(true);
    return response;
  }

  private static fetchAndPatchNumericAsync(
    url: string,
    key: string,
    mimeType: string,
    response: WebResourceResponse
  ): void {
    const client = http.createHttp();
    client
      .request(url, {
        method: http.RequestMethod.GET,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 10000,
        readTimeout: 12000,
        header: {
          'Referer': 'https://m.pinduoduo.net/'
        }
      })
      .then((res: http.HttpResponse) => {
        if (res.responseCode === 200 && typeof res.result === 'string' && res.result.length > 0) {
          const patched = PddBundleAdapter.patchNumericChunk(res.result);
          const finalSource = patched !== null ? patched : res.result;
          PddBundleCache.storeMemory(key, { data: finalSource, mimeType: mimeType });
          PddBundleCache.writeDiskText(key, finalSource);
          response.setResponseData(finalSource);
          response.setResponseEncoding('utf-8');
          response.setResponseMimeType(mimeType);
          response.setResponseCode(200);
          response.setReasonMessage('OK');
          response.setResponseHeader([
            { headerKey: 'Cache-Control', headerValue: 'public, max-age=31536000, immutable' },
            { headerKey: 'Access-Control-Allow-Origin', headerValue: 'https://m.pinduoduo.net' }
          ]);
        } else {
          response.setResponseData('');
          response.setResponseEncoding('utf-8');
          response.setResponseMimeType(mimeType);
          response.setResponseCode(502);
          response.setReasonMessage('Bad Gateway');
        }
        response.setResponseIsReady(true);
        client.destroy();
      })
      .catch(() => {
        response.setResponseData('');
        response.setResponseEncoding('utf-8');
        response.setResponseMimeType(mimeType);
        response.setResponseCode(502);
        response.setReasonMessage('Bad Gateway');
        response.setResponseIsReady(true);
        client.destroy();
      });
  }

  private static prefetchStaticAsync(url: string, key: string, mimeType: string): void {
    const client = http.createHttp();
    client
      .request(url, {
        method: http.RequestMethod.GET,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 10000,
        readTimeout: 12000
      })
      .then((res: http.HttpResponse) => {
        if (res.responseCode === 200 && typeof res.result === 'string' && res.result.length > 0) {
          PddBundleCache.storeMemory(key, { data: res.result, mimeType: mimeType });
          PddBundleCache.writeDiskText(key, res.result);
        }
        client.destroy();
      })
      .catch(() => {
        client.destroy();
      });
  }

  private static storeMemory(key: string, entry: CachedBundle): void {
    if (PddBundleCache.memoryCache.size >= 40) {
      PddBundleCache.memoryCache.clear();
    }
    PddBundleCache.memoryCache.set(key, entry);
  }

  private static readDiskText(key: string): string | null {
    if (PddBundleCache.cacheDir.length === 0) {
      return null;
    }
    const filePath = PddBundleCache.cacheDir + '/' + key;
    try {
      if (!fs.accessSync(filePath)) {
        return null;
      }
      const stat = fs.statSync(filePath);
      if (stat.size <= 0 || stat.size > 8 * 1024 * 1024) {
        return null;
      }
      const file = fs.openSync(filePath, fs.OpenMode.READ_ONLY);
      const buf = new ArrayBuffer(stat.size);
      fs.readSync(file.fd, buf);
      fs.closeSync(file);
      const decoder = util.TextDecoder.create('utf-8', { ignoreBOM: true });
      return decoder.decodeToString(new Uint8Array(buf));
    } catch (_err) {
      return null;
    }
  }

  private static writeDiskText(key: string, content: string): void {
    if (PddBundleCache.cacheDir.length === 0) {
      return;
    }
    const filePath = PddBundleCache.cacheDir + '/' + key;
    try {
      const file = fs.openSync(
        filePath,
        fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC
      );
      fs.writeSync(file.fd, content);
      fs.closeSync(file);
    } catch (_err) {
      // Ignore disk cache write errors
    }
  }

  private static cacheKey(url: string): string {
    let hash1 = 0x811c9dc5;
    let hash2 = 5381;
    for (let i = 0; i < url.length; i++) {
      const ch = url.charCodeAt(i);
      hash1 ^= ch;
      hash1 = Math.imul(hash1, 0x01000193) >>> 0;
      hash2 = ((hash2 << 5) + hash2 + ch) >>> 0;
    }
    const ext = url.endsWith('.css') ? '.css' : '.js';
    return hash1.toString(16) + '_' + hash2.toString(16) + ext;
  }
}
