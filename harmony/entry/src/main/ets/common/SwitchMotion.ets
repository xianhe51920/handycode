export class SwitchMotion {
  private readonly maxPage: number;
  private currentPosition: number = 0;
  private currentSelected: number = 0;

  constructor(initial: number, pageCount: number = 4) {
    this.maxPage = Math.max(1, pageCount - 1);
    this.commit(initial);
  }

  get position(): number {
    return this.currentPosition;
  }

  get selected(): number {
    return this.currentSelected;
  }

  get pageCount(): number {
    return this.maxPage + 1;
  }

  setPosition(value: number): void {
    this.currentPosition = Math.max(0, Math.min(this.maxPage, value));
  }

  drag(start: number, delta: number, width: number): void {
    if (width <= 0) {
      this.setPosition(start);
      return;
    }
    const raw = start - delta / width;
    const minPos = Math.max(0, this.currentSelected - 1);
    const maxPos = Math.min(this.maxPage, this.currentSelected + 1);
    this.setPosition(Math.max(minPos, Math.min(maxPos, raw)));
  }

  scrub(start: number, delta: number, stepWidth: number): void {
    this.setPosition(stepWidth > 0 ? start + delta / stepWidth : start);
  }

  target(cancelled: boolean): number {
    if (cancelled || Math.abs(this.currentPosition - this.currentSelected) === 0.5) {
      return this.currentSelected;
    }
    return Math.max(0, Math.min(this.maxPage, Math.round(this.currentPosition)));
  }

  targetWithVelocity(cancelled: boolean, velocityVp: number, distanceVp: number): number {
    if (cancelled) {
      return this.currentSelected;
    }
    if (Math.abs(velocityVp) >= 600 && Math.abs(distanceVp) >= 24) {
      return velocityVp < 0
        ? Math.min(this.maxPage, Math.floor(this.currentPosition) + 1)
        : Math.max(0, Math.ceil(this.currentPosition) - 1);
    }
    return this.target(false);
  }

  commit(page: number): void {
    this.currentSelected = Math.max(0, Math.min(this.maxPage, page));
    this.currentPosition = this.currentSelected;
  }

  offset(page: number, extent: number): number {
    return (page - this.currentPosition) * extent;
  }

  static durationMs(distance: number): number {
    return Math.round(140 + 180 * Math.min(1.4, Math.abs(distance)));
  }
}
