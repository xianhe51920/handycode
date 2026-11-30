@Component
export struct ThemeToggle {
  @Prop dark: boolean = false;
  onToggle: (nextDark: boolean) => void = () => {};
  @State private pressed: boolean = false;

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Image($rawfile('assets/glass-theme-light.png'))
        .width(74)
        .height(44)
        .objectFit(ImageFit.Contain)
        .opacity(this.dark ? 0 : 1)
        .animation({ duration: 220, curve: Curve.EaseInOut })

      Image($rawfile('assets/glass-theme-dark.png'))
        .width(74)
        .height(44)
        .objectFit(ImageFit.Contain)
        .opacity(this.dark ? 1 : 0)
        .animation({ duration: 220, curve: Curve.EaseInOut })
    }
    .width(74)
    .height(44)
    .scale({ x: this.pressed ? 0.94 : 1.0, y: this.pressed ? 0.94 : 1.0 })
    .animation({ duration: 150, curve: Curve.EaseOut })
    .accessibilityText(this.dark ? '切换外观模式，当前为深色' : '切换外观模式，当前为浅色')
    .onTouch((event: TouchEvent) => {
      if (event.type === TouchType.Down) {
        this.pressed = true;
      } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
        this.pressed = false;
      }
    })
    .onClick(() => {
      this.onToggle(!this.dark);
    })
  }
}
