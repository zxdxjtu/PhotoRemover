/**
 * 加载组件
 * 通用的加载状态显示组件
 */
@Component
export struct LoadingComponent {
  @Prop message: string = '加载中...';
  @Prop loadingSize: number = 48;
  @Prop color: ResourceColor = Color.White;
  @Prop showMessage: boolean = true;
  
  build() {
    Column() {
      LoadingProgress()
        .width(this.loadingSize)
        .height(this.loadingSize)
        .color(this.color)
      
      if (this.showMessage) {
        Text(this.message)
          .fontSize(14)
          .fontColor(this.color)
          .margin({ top: 15 })
          .textAlign(TextAlign.Center)
      }
    }
    .width('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }
}