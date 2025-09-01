/**
 * 空状态组件
 * 用于显示没有数据时的友好提示
 */
@Component
export struct EmptyComponent {
  @Prop message: string = '暂无数据';
  @Prop description: string = '';
  @Prop icon: ResourceStr = '📷';
  @Prop actionText: string = '';
  onActionClick?: () => void;
  
  build() {
    Column() {
      // 图标
      Text(this.icon)
        .fontSize(60)
        .margin({ bottom: 20 })
      
      // 主要消息
      Text(this.message)
        .fontSize(18)
        .fontWeight(FontWeight.Medium)
        .fontColor('#666666')
        .margin({ bottom: 10 })
        .textAlign(TextAlign.Center)
      
      // 描述信息
      if (this.description) {
        Text(this.description)
          .fontSize(14)
          .fontColor('#999999')
          .textAlign(TextAlign.Center)
          .margin({ bottom: 30 })
          .padding({ left: 20, right: 20 })
      }
      
      // 操作按钮
      if (this.actionText && this.onActionClick) {
        Button(this.actionText)
          .fontSize(14)
          .backgroundColor('#007AFF')
          .borderRadius(20)
          .padding({ left: 20, right: 20, top: 8, bottom: 8 })
          .onClick(this.onActionClick)
      }
    }
    .width('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .padding(40)
  }
}