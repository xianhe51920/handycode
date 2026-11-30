export class PlatformTabBridge {
  private showHandler: (() => void) | null = null;
  private prewarmHandler: (() => void) | null = null;
  private pauseHandler: (() => void) | null = null;
  private resetHandler: (() => void) | null = null;
  private goBackHandler: (() => boolean) | null = null;
  private checkScanHandler: ((cb: (visible: boolean) => void) => void) | null = null;
  private upgradeFreshHandler: (() => void) | null = null;
  private externalRefreshHandler: (() => void) | null = null;

  private pendingMode: string = 'none';
  private pendingUpgradeFresh: boolean = false;

  attach(
    onShow: () => void,
    onPrewarm: () => void,
    onPause: () => void,
    onReset: () => void,
    onGoBack: () => boolean,
    onCheckScan: (cb: (visible: boolean) => void) => void,
    onUpgradeFresh?: () => void,
    onExternalRefresh?: () => void
  ): void {
    this.showHandler = onShow;
    this.prewarmHandler = onPrewarm;
    this.pauseHandler = onPause;
    this.resetHandler = onReset;
    this.goBackHandler = onGoBack;
    this.checkScanHandler = onCheckScan;
    this.upgradeFreshHandler = onUpgradeFresh ?? null;
    this.externalRefreshHandler = onExternalRefresh ?? null;

    if (this.pendingUpgradeFresh && this.upgradeFreshHandler !== null) {
      this.pendingUpgradeFresh = false;
      this.upgradeFreshHandler();
    }
    if (this.pendingMode === 'show') {
      this.pendingMode = 'none';
      onShow();
    } else if (this.pendingMode === 'prewarm') {
      this.pendingMode = 'none';
      onPrewarm();
    } else if (this.pendingMode === 'pause') {
      this.pendingMode = 'none';
      onPause();
    }
  }

  detach(): void {
    this.showHandler = null;
    this.prewarmHandler = null;
    this.pauseHandler = null;
    this.resetHandler = null;
    this.goBackHandler = null;
    this.checkScanHandler = null;
    this.upgradeFreshHandler = null;
    this.externalRefreshHandler = null;
  }

  show(): void {
    if (this.showHandler !== null) {
      this.showHandler();
    } else {
      this.pendingMode = 'show';
    }
  }

  prewarm(): void {
    if (this.prewarmHandler !== null) {
      this.prewarmHandler();
    } else if (this.pendingMode === 'none') {
      this.pendingMode = 'prewarm';
    }
  }

  pause(): void {
    if (this.pauseHandler !== null) {
      this.pauseHandler();
    } else {
      this.pendingMode = 'pause';
    }
  }

  reset(): void {
    this.pendingMode = 'none';
    if (this.resetHandler !== null) {
      this.resetHandler();
    }
  }

  goBack(): boolean {
    return this.goBackHandler !== null ? this.goBackHandler() : false;
  }

  checkVisibleScanCode(cb: (visible: boolean) => void): void {
    if (this.checkScanHandler !== null) {
      this.checkScanHandler(cb);
    } else {
      cb(false);
    }
  }

  markUpgradeFreshLoad(): void {
    if (this.upgradeFreshHandler !== null) {
      this.upgradeFreshHandler();
    } else {
      this.pendingUpgradeFresh = true;
    }
  }

  refreshAfterExternalLogin(): void {
    if (this.externalRefreshHandler !== null) {
      this.externalRefreshHandler();
    }
  }
}
