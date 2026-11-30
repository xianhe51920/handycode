export class TaobaoLoadGuard {
  private static readonly TIMEOUT_MS: number = 30000;
  private remaining: number = 0;
  private resumedAt: number = -1;
  private waiting: boolean = false;

  begin(): void {
    if (this.waiting) {
      return;
    }
    this.waiting = true;
    this.remaining = TaobaoLoadGuard.TIMEOUT_MS;
  }

  stop(): void {
    this.waiting = false;
    this.resumedAt = -1;
  }

  pause(now: number): void {
    if (this.resumedAt < 0) {
      return;
    }
    this.remaining = this.remainingAt(now);
    this.resumedAt = -1;
  }

  resume(now: number): void {
    if (this.waiting && this.resumedAt < 0) {
      this.resumedAt = now;
    }
  }

  delay(now: number): number {
    return this.resumedAt < 0 ? -1 : this.remainingAt(now);
  }

  private remainingAt(now: number): number {
    return Math.max(0, this.remaining - (now - this.resumedAt));
  }
}
