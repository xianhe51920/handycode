import { AppTheme } from '../common/AppTheme';

@Component
export struct PickupLoadingView {
  @Prop dark: boolean = false;
  @Prop singleCard: boolean = false;
  @Prop @Watch('onAnimatingChanged') animating: boolean = true;
  @State private pulseStep: number = 0;
  private timerId: number = -1;

  aboutToAppear(): void {
    this.syncTimer();
  }

  aboutToDisappear(): void {
    this.stopTimer();
  }

  private onAnimatingChanged(): void {
    this.syncTimer();
  }

  private syncTimer(): void {
    if (this.animating) {
      if (this.timerId === -1) {
        this.timerId = setInterval(() => {
          this.pulseStep = (this.pulseStep + 1) % 3;
        }, 280);
      }
    } else {
      this.stopTimer();
    }
  }

  private stopTimer(): void {
    if (this.timerId !== -1) {
      clearInterval(this.timerId);
      this.timerId = -1;
    }
  }

  private dotOpacity(index: number): number {
    if (!this.animating) {
      return 0.45;
    }
    return this.pulseStep === index ? 1.0 : 0.3;
  }

  build() {
    Column() {
      Stack({ alignContent: Alignment.Center }) {
        Column()
          .width('100%')
          .height(this.singleCard ? 250 : 236)
          .backgroundColor(AppTheme.surface(this.dark))
          .borderRadius(16)
          .border({ width: 1, color: AppTheme.border(this.dark) })

        Column({ space: 10 }) {
          Row({ space: 7 }) {
            Circle({ width: 7, height: 7 })
              .fill(AppTheme.muted(this.dark))
              .opacity(this.dotOpacity(0))
              .animation({ duration: 220, curve: Curve.EaseInOut })
            Circle({ width: 7, height: 7 })
              .fill(AppTheme.muted(this.dark))
              .opacity(this.dotOpacity(1))
              .animation({ duration: 220, curve: Curve.EaseInOut })
            Circle({ width: 7, height: 7 })
              .fill(AppTheme.muted(this.dark))
              .opacity(this.dotOpacity(2))
              .animation({ duration: 220, curve: Curve.EaseInOut })
          }

          Text('正在准备取件信息')
            .fontSize(13)
            .fontColor(AppTheme.muted(this.dark))
        }
      }
      .width('100%')

      if (!this.singleCard) {
        Column()
          .width('100%')
          .height(210)
          .margin({ top: 14 })
          .backgroundColor(AppTheme.surface(this.dark))
          .borderRadius(16)
          .border({ width: 1, color: AppTheme.border(this.dark) })
      }
    }
    .width('100%')
    .height('100%')
    .padding({ left: 10, right: 10, top: 12, bottom: 12 })
    .backgroundColor(AppTheme.bg(this.dark))
  }
}
