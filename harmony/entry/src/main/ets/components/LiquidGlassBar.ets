import { AppTheme } from '../common/AppTheme';

@Component
export struct LiquidGlassBar {
  @Prop dark: boolean = false;
  @Prop scrollPosition: number = 1;
  @Prop selected: number = 1;
  onSelect: (index: number) => void = () => {};
  onScrubBegan: () => void = () => {};
  onScrubChanged: (deltaVp: number, slotSpanVp: number) => void = () => {};
  onScrubEnded: (velocityVp: number, deltaVp: number, cancelled: boolean) => void = () => {};

  private readonly titles: string[] = ['菜鸟', '淘宝', '拼多多', '京东'];
  @State private pillWidth: number = 336;

  private slotSpan(): number {
    return Math.max(40, (this.pillWidth - 8) / this.titles.length);
  }

  private indicatorWidth(): number {
    const innerW = Math.max(160, this.pillWidth - 8);
    const slotW = innerW / this.titles.length;
    const frac = Math.abs(this.scrollPosition - Math.round(this.scrollPosition));
    const stretch = 1 + 0.14 * Math.sin(Math.PI * Math.min(1, frac * 2));
    return Math.min(innerW, Math.max(40, slotW) * stretch);
  }

  private indicatorLeft(): number {
    const slotW = this.slotSpan();
    const indW = this.indicatorWidth();
    const centerX = 4 + (this.scrollPosition + 0.5) * slotW;
    return Math.min(Math.max(3, centerX - indW / 2), Math.max(3, this.pillWidth - indW - 3));
  }

  private labelColor(index: number): string {
    const nearest = Math.round(this.scrollPosition);
    return index === nearest ? AppTheme.accentText(this.dark) : AppTheme.muted(this.dark);
  }

  build() {
    Row() {
      Stack({ alignContent: Alignment.TopStart }) {
        // Sliding liquid glass pill indicator
        Stack() {
          Row()
            .width('100%')
            .height('45%')
            .borderRadius(18)
            .linearGradient({
              angle: 180,
              colors: this.dark
                ? [['#38FFFFFF', 0.0], ['#00FFFFFF', 1.0]]
                : [['#A8FFFFFF', 0.0], ['#00FFFFFF', 1.0]]
            })
        }
        .alignContent(Alignment.Top)
        .width(this.indicatorWidth())
        .height(42)
        .margin({ left: this.indicatorLeft(), top: 4 })
        .borderRadius(21)
        .border({
          width: 1.2,
          color: this.dark ? '#66FFFFFF' : '#EEFFFFFF'
        })
        .linearGradient({
          angle: 135,
          colors: this.dark
            ? [['#36FF784E', 0.0], ['#2A2A3446', 0.5], ['#42FF784E', 1.0]]
            : [['#D8FFF5EF', 0.0], ['#C8FFEEE6', 0.5], ['#E6FFE2D4', 1.0]]
        })
        .hitTestBehavior(HitTestMode.None)

        // Four tab buttons
        Row() {
          ForEach(this.titles, (title: string, idx: number) => {
            Column() {
              Text(title)
                .fontSize(13.5)
                .fontWeight(idx === this.selected ? FontWeight.Bold : FontWeight.Medium)
                .fontColor(this.labelColor(idx))
            }
            .layoutWeight(1)
            .height(44)
            .justifyContent(FlexAlign.Center)
            .alignItems(HorizontalAlign.Center)
            .accessibilityText('切换到' + title)
            .onClick(() => {
              this.onSelect(idx);
            })
          }, (title: string) => title)
        }
        .width('100%')
        .height(50)
        .padding({ left: 4, right: 4 })
        .alignItems(VerticalAlign.Center)
      }
      .width('100%')
      .constraintSize({ maxWidth: 420 })
      .height(50)
      .borderRadius(25)
      .clip(true)
      .backdropBlur(28)
      .linearGradient({
        angle: 180,
        colors: this.dark
          ? [['#B8212836', 0.0], ['#9E161B24', 0.55], ['#AE1C222E', 1.0]]
          : [['#C8FFFFFF', 0.0], ['#A8F6F8FC', 0.55], ['#BAFFFFFF', 1.0]]
      })
      .border({
        width: 1.15,
        color: this.dark ? '#3AFFFFFF' : '#B8FFFFFF'
      })
      .shadow({
        radius: 20,
        color: this.dark ? '#5C000000' : '#1F182438',
        offsetX: 0,
        offsetY: 5
      })
      .onAreaChange((_oldVal: Area, newVal: Area) => {
        const w = Number(newVal.width);
        if (w > 80) {
          this.pillWidth = w;
        }
      })
      .gesture(
        PanGesture({ direction: PanDirection.Horizontal, distance: 4 })
          .onActionStart(() => {
            this.onScrubBegan();
          })
          .onActionUpdate((event: GestureEvent) => {
            this.onScrubChanged(event.offsetX, this.slotSpan());
          })
          .onActionEnd((event: GestureEvent) => {
            this.onScrubEnded(event.velocityX, event.offsetX, false);
          })
          .onActionCancel(() => {
            this.onScrubEnded(0, 0, true);
          })
      )
    }
    .width('100%')
    .height(64)
    .padding({ left: 12, right: 12 })
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)
  }
}
