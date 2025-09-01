import { GestureDirection } from '../models/GestureModel';

/**
 * 手势指示器组件
 * 显示当前手势的方向、进度和操作提示
 */
@Component
export struct GestureIndicator {
  @Prop direction: GestureDirection = GestureDirection.NONE;
  @Prop progress: number = 0;
  @Prop showProgress: boolean = true;
  @Prop size: 'small' | 'medium' | 'large' = 'medium';
  
  /**
   * 获取手势图标
   */
  private getGestureIcon(): string {
    switch (this.direction) {
      case GestureDirection.LEFT:
        return '🗑️';
      case GestureDirection.UP:
        return '✅';
      case GestureDirection.RIGHT:
        return '➡️';
      case GestureDirection.DOWN:
        return '⬇️';
      default:
        return '👆';
    }
  }
  
  /**
   * 获取手势文本
   */
  private getGestureText(): string {
    switch (this.direction) {
      case GestureDirection.LEFT:
        return '删除照片';
      case GestureDirection.UP:
        return '保留照片';
      case GestureDirection.RIGHT:
        return '右滑';
      case GestureDirection.DOWN:
        return '下滑';
      default:
        return '滑动操作';
    }
  }
  
  /**
   * 获取手势颜色
   */
  private getGestureColor(): ResourceColor {
    switch (this.direction) {
      case GestureDirection.LEFT:
        return '#FF3B30'; // 红色 - 删除
      case GestureDirection.UP:
        return '#34C759'; // 绿色 - 保留
      case GestureDirection.RIGHT:
        return '#007AFF'; // 蓝色
      case GestureDirection.DOWN:
        return '#FF9500'; // 橙色
      default:
        return Color.White;
    }
  }
  
  /**
   * 获取图标大小
   */
  private getIconSize(): number {
    switch (this.size) {
      case 'small':
        return 32;
      case 'medium':
        return 40;
      case 'large':
        return 48;
      default:
        return 40;
    }
  }
  
  /**
   * 获取文本大小
   */
  private getTextSize(): number {
    switch (this.size) {
      case 'small':
        return 12;
      case 'medium':
        return 16;
      case 'large':
        return 18;
      default:
        return 16;
    }
  }
  
  /**
   * 获取进度条宽度
   */
  private getProgressWidth(): number {
    switch (this.size) {
      case 'small':
        return 150;
      case 'medium':
        return 200;
      case 'large':
        return 250;
      default:
        return 200;
    }
  }
  
  build() {
    Column() {
      // 方向指示图标
      Text(this.getGestureIcon())
        .fontSize(this.getIconSize())
        .fontColor(Color.White)
        .opacity(Math.max(0.6, this.progress))
        .textShadow({ radius: 2, color: 'rgba(0,0,0,0.5)', offsetX: 1, offsetY: 1 })
      
      // 操作提示文本
      Text(this.getGestureText())
        .fontSize(this.getTextSize())
        .fontColor(Color.White)
        .fontWeight(FontWeight.Medium)
        .opacity(Math.max(0.7, this.progress))
        .margin({ top: 8 })
        .textShadow({ radius: 2, color: 'rgba(0,0,0,0.8)', offsetX: 1, offsetY: 1 })
      
      // 进度条
      if (this.showProgress && this.progress > 0) {
        Progress({
          value: this.progress * 100,
          total: 100,
          type: ProgressType.Linear
        })
          .width(this.getProgressWidth())
          .height(4)
          .color(this.getGestureColor())
          .backgroundColor('rgba(255,255,255,0.3)')
          .margin({ top: 15 })
          .opacity(this.progress)
          .borderRadius(2)
      }
      
      // 进度百分比文本
      if (this.showProgress && this.progress > 0.1) {
        Text(`${(this.progress * 100).toFixed(0)}%`)
          .fontSize(12)
          .fontColor(Color.White)
          .fontWeight(FontWeight.Bold)
          .opacity(this.progress)
          .margin({ top: 8 })
          .textShadow({ radius: 2, color: 'rgba(0,0,0,0.8)', offsetX: 1, offsetY: 1 })
      }
    }
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .padding(20)
  }
}

/**
 * 简化版手势提示组件
 * 用于底部操作区域的手势提示
 */
@Component
export struct GestureHint {
  @Prop direction: GestureDirection;
  @Prop text: string;
  @Prop icon?: string;
  
  build() {
    Column() {
      Text(this.icon || this.getDefaultIcon())
        .fontSize(24)
        .margin({ bottom: 4 })
      
      Text(this.text)
        .fontSize(10)
        .fontColor('#CCCCCC')
        .textAlign(TextAlign.Center)
    }
    .alignItems(HorizontalAlign.Center)
  }
  
  private getDefaultIcon(): string {
    switch (this.direction) {
      case GestureDirection.LEFT:
        return '👈';
      case GestureDirection.UP:
        return '👆';
      default:
        return '👆';
    }
  }
}