@Component
export struct PlatformIconView {
  @Prop index: number = 0;
  @Prop iconSize: number = 28;
  @Prop cornerRadiusVp: number = 6;

  build() {
    if (this.index === 0) {
      Image($rawfile('icons/ic_cainiao_official.webp'))
        .width(this.iconSize)
        .height(this.iconSize)
        .objectFit(ImageFit.Contain)
        .borderRadius(this.cornerRadiusVp)
        .clip(true)
    } else if (this.index === 1) {
      Image($rawfile('icons/ic_taobao.png'))
        .width(this.iconSize)
        .height(this.iconSize)
        .objectFit(ImageFit.Contain)
        .borderRadius(this.cornerRadiusVp)
        .clip(true)
    } else if (this.index === 2) {
      Image($rawfile('icons/ic_pinduoduo.png'))
        .width(this.iconSize)
        .height(this.iconSize)
        .objectFit(ImageFit.Contain)
        .borderRadius(this.cornerRadiusVp)
        .clip(true)
    } else {
      Stack({ alignContent: Alignment.Center }) {
        Text('JD')
          .fontSize(Math.max(11, Math.round(this.iconSize * 0.46)))
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
      }
      .width(this.iconSize)
      .height(this.iconSize)
      .backgroundColor('#E1251B')
      .borderRadius(this.cornerRadiusVp)
    }
  }
}
