import { PhotoModel, PhotoStatus } from '../models/PhotoModel';
import { PhotoService } from '../services/PhotoService';
import { LoadingComponent } from '../common/LoadingComponent';
import { EmptyComponent } from '../common/EmptyComponent';
import router from '@ohos.router';

/**
 * 照片完成页面
 * 显示标记删除的照片列表，支持多选恢复和最终确认删除
 */
@Entry
@Component
struct PhotoCompletionPage {
  @State private markedPhotos: PhotoModel[] = [];
  @State private selectedIndices: number[] = [];
  @State private isDeleting: boolean = false;
  @State private deleteProgress: number = 0;
  @State private deleteErrorMessage: string = '';
  @State private showManualDeleteGuide: boolean = false;
  @State private actualDeleteCount: number = 0; // 实际要删除的照片数量
  
  // 动画状态
  @State private fadeInOpacity: number = 0;
  @State private slideUpOffset: number = 50;
  @State private buttonScale: number = 1;
  
  // 服务实例
  private photoService = PhotoService.getInstance();
  
  async aboutToAppear(): Promise<void> {
    await this.loadMarkedPhotos();
    
    // 启动进入动画
    this.startEntranceAnimation();
  }
  
  /**
   * 启动进入动画
   */
  private startEntranceAnimation(): void {
    setTimeout(() => {
      this.fadeInOpacity = 1;
      this.slideUpOffset = 0;
    }, 100);
  }
  
  /**
   * 加载标记删除的照片
   */
  private async loadMarkedPhotos(): Promise<void> {
    try {
      // 从路由参数获取标记删除的照片
      interface RouteParams {
        markedPhotos?: PhotoModel[]
      }
      const params = router.getParams() as RouteParams;
      this.markedPhotos = params?.markedPhotos || [];
      
      // 初始化实际删除数量（默认全部选中状态）
      this.actualDeleteCount = this.markedPhotos.length;
      
      console.info(`加载了 ${this.markedPhotos.length} 张待删除照片，初始实际删除数量 ${this.actualDeleteCount}`);
    } catch (error) {
      console.error('加载待删除照片失败:', JSON.stringify(error));
    }
  }
  
  /**
   * 切换照片选中状态
   */
  private toggleSelection(index: number): void {
    const selectedIndex = this.selectedIndices.indexOf(index);
    
    if (selectedIndex >= 0) {
      // 取消选中
      this.selectedIndices.splice(selectedIndex, 1);
    } else {
      // 选中
      this.selectedIndices.push(index);
    }
    
    // 更新实际删除数量
    this.updateActualDeleteCount();
    
    console.info(`照片选择状态更新，已选中 ${this.selectedIndices.length} 张，实际删除 ${this.actualDeleteCount} 张`);
  }
  
  /**
   * 全选/取消全选
   */
  private toggleSelectAll(): void {
    if (this.selectedIndices.length === this.markedPhotos.length) {
      // 当前全选，取消全选
      this.selectedIndices = [];
    } else {
      // 当前未全选，全选
      this.selectedIndices = this.markedPhotos.map((_, index) => index);
    }
    
    // 更新实际删除数量
    this.updateActualDeleteCount();
  }
  
  /**
   * 恢复选中的照片
   */
  private restoreSelectedPhotos(): void {
    if (this.selectedIndices.length === 0) return;
    
    // 按索引倒序删除，避免索引错乱
    const sortedIndices = this.selectedIndices.sort((a, b) => b - a);
    
    sortedIndices.forEach(index => {
      if (index < this.markedPhotos.length) {
        this.markedPhotos.splice(index, 1);
      }
    });
    
    console.info(`恢复了 ${this.selectedIndices.length} 张照片`);
    this.selectedIndices = [];
  }
  
  
  /**
   * 执行最终删除
   */
  private async executeDelete(): Promise<void> {
    console.info('executeDelete 被调用');
    
    if (this.markedPhotos.length === 0) {
      console.warn('executeDelete: 没有照片需要删除');
      return;
    }
    
    console.info(`executeDelete: 开始删除 ${this.actualDeleteCount} 张照片`);
    this.isDeleting = true;
    this.deleteProgress = 0;
    
    try {
      // 获取实际要删除的照片URI
      let urisToDelete: string[];
      if (this.selectedIndices.length === 0) {
        // 没有特别选中，删除所有标记的照片
        urisToDelete = this.markedPhotos.map(photo => photo.uri);
      } else {
        // 只删除选中的照片
        urisToDelete = this.selectedIndices.map(index => this.markedPhotos[index].uri);
      }
      
      console.info(`待删除照片URI列表:`, urisToDelete);
      console.info(`PhotoService是否在Picker模式: ${this.photoService.isPickerModeEnabled()}`);
      
      // 模拟删除进度（实际删除可能很快）
      const progressInterval = setInterval(() => {
        this.deleteProgress += 10;
        console.info(`删除进度: ${this.deleteProgress}%`);
        if (this.deleteProgress >= 90) {
          clearInterval(progressInterval);
        }
      }, 50);
      
      // 执行删除操作
      console.info('开始调用 photoService.deletePhotos');
      const result = await this.photoService.deletePhotos(urisToDelete);
      console.info('删除操作结果:', result);
      
      clearInterval(progressInterval);
      this.deleteProgress = 100;
      
      if (result.success) {
        console.info(`照片删除成功: 成功删除${result.deletedCount}张，失败${result.failedCount}张`);
        
        // 延迟一下让用户看到完成状态
        setTimeout(() => {
          console.info('删除完成，返回选择页面');
          this.goBackToSelection();
        }, 1000);
      } else {
        console.error('照片删除失败:', result.message);
        console.error('删除错误详情:', result.errors);
        
        // 如果是需要手动删除的情况，显示指导界面
        if (result.message.includes('手动') || result.message.includes('系统安全限制')) {
          this.showManualDeleteGuide = true;
          this.deleteErrorMessage = '';
        } else {
          // 其他错误，显示错误信息
          this.deleteErrorMessage = result.message;
          
          // 3秒后清除错误信息
          setTimeout(() => {
            this.deleteErrorMessage = '';
          }, 3000);
        }
      }
    } catch (error) {
      console.error('删除照片时出错:', JSON.stringify(error));
      this.deleteErrorMessage = '删除时出现异常错误';
      
      // 显示错误信息3秒后清除
      setTimeout(() => {
        this.deleteErrorMessage = '';
      }, 3000);
    } finally {
      console.info('executeDelete 完成，设置 isDeleting = false');
      this.isDeleting = false;
    }
  }
  
  /**
   * 返回照片选择页面
   */
  private goBackToSelection(): void {
    router.back();
  }
  
  /**
   * 获取选中状态文本
   */
  private getSelectionText(): string {
    if (this.selectedIndices.length === 0) {
      return `点击照片进行选择（当前将删除全部 ${this.actualDeleteCount} 张）`;
    } else {
      return `已选择 ${this.selectedIndices.length} 张照片，将删除 ${this.actualDeleteCount} 张`;
    }
  }
  
  /**
   * 更新实际删除数量
   */
  private updateActualDeleteCount(): void {
    if (this.selectedIndices.length === 0) {
      // 没有选中任何照片，表示删除全部
      this.actualDeleteCount = this.markedPhotos.length;
    } else {
      // 删除选中的照片
      this.actualDeleteCount = this.selectedIndices.length;
    }
    
    console.info(`更新实际删除数量: ${this.actualDeleteCount}`);
  }
  
  build() {
    Stack() {
      // 主要内容区域 - 全屏显示
      Column() {
        if (this.isDeleting) {
          this.buildModernDeletingView();
        } else if (this.showManualDeleteGuide) {
          this.buildManualDeleteGuideView();
        } else if (this.markedPhotos.length === 0) {
          this.buildModernEmptyView();
        } else {
          this.buildModernConfirmView();
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(Color.Black)
      
      // 浮动返回按钮
      this.buildFloatingBackButton()
      
      
      // 错误信息提示
      if (this.deleteErrorMessage) {
        this.buildErrorToast()
      }
    }
    .width('100%')
    .height('100%')
  }
  
  /**
   * 浮动返回按钮
   */
  @Builder
  private buildFloatingBackButton() {
    Button('←')
      .width(44)
      .height(44)
      .borderRadius(22)
      .fontSize(20)
      .fontWeight(FontWeight.Bold)
      .fontColor(Color.White)
      .backgroundColor('rgba(0,0,0,0.6)')
      .backdropBlur(10)
      .position({ x: 20, y: 50 })
      .zIndex(100)
      .onClick(() => this.goBackToSelection())
  }
  
  /**
   * 现代删除进行中视图
   */
  @Builder
  private buildModernDeletingView() {
    Column() {
      // 现代化进度圈
      Stack() {
        Progress({
          value: this.deleteProgress,
          total: 100,
          type: ProgressType.Ring
        })
          .width(140)
          .height(140)
          .color('#FF3B30')
          .backgroundColor('rgba(255,255,255,0.1)')
          .style({ strokeWidth: 6 })
        
        Column() {
          Text(`${this.deleteProgress}%`)
            .fontSize(28)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
          
          Text('删除中')
            .fontSize(14)
            .fontColor('rgba(255,255,255,0.8)')
            .margin({ top: 4 })
        }
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      }
      .width(140)
      .height(140)
      .margin({ bottom: 40 })
      
      Text(`正在删除 ${this.actualDeleteCount} 张照片`)
        .fontSize(16)
        .fontColor('rgba(255,255,255,0.9)')
        .textAlign(TextAlign.Center)
        .lineHeight(24)
      
      Text('请勿关闭应用')
        .fontSize(14)
        .fontColor('rgba(255,255,255,0.6)')
        .margin({ top: 8 })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }
  
  /**
   * 现代空状态视图
   */
  @Builder
  private buildModernEmptyView() {
    Column() {
      Text('✨')
        .fontSize(80)
        .margin({ bottom: 40 })
      
      Text('全部完成')
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .fontColor(Color.White)
        .margin({ bottom: 16 })
      
      Text('所有照片都已经被处理完成')
        .fontSize(16)
        .fontColor('rgba(255,255,255,0.7)')
        .textAlign(TextAlign.Center)
        .margin({ bottom: 40 })
      
      Button('返回主页')
        .fontSize(16)
        .fontColor(Color.Black)
        .backgroundColor(Color.White)
        .borderRadius(25)
        .padding({ left: 30, right: 30, top: 12, bottom: 12 })
        .onClick(() => this.goBackToSelection())
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }
  
  /**
   * 现代确认视图
   */
  @Builder
  private buildModernConfirmView() {
    Column() {
      // 顶部标题区域
      Column() {
        Text('🗑️')
          .fontSize(60)
          .margin({ bottom: 20 })
        
        Text('确认删除')
          .fontSize(28)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
          .margin({ bottom: 12 })
        
        Text(`${this.markedPhotos.length} 张照片将被永久删除`)
          .fontSize(16)
          .fontColor('rgba(255,255,255,0.8)')
          .textAlign(TextAlign.Center)
      }
      .margin({ top: 80, bottom: 40 })
      .opacity(this.fadeInOpacity)
      .translate({ x: 0, y: this.slideUpOffset })
      .animation({
        duration: 600,
        curve: Curve.EaseInOut
      })
      
      // 照片选择网格
      if (this.markedPhotos.length > 0) {
        this.buildPhotoSelectionGrid()
      }
      
      Blank()
      
      // 底部操作区域
      this.buildModernActionButtons()
    }
    .width('100%')
    .height('100%')
    .alignItems(HorizontalAlign.Center)
  }
  
  /**
   * 照片选择网格
   */
  @Builder
  private buildPhotoSelectionGrid() {
    Column() {
      // 选择状态提示
      Text(this.getSelectionText())
        .fontSize(14)
        .fontColor('rgba(255,255,255,0.8)')
        .textAlign(TextAlign.Center)
        .margin({ bottom: 20 })
        .lineHeight(20)
      
      // 照片网格
      Grid() {
        ForEach(this.markedPhotos, (photo: PhotoModel, index: number) => {
          GridItem() {
            this.buildSelectablePhoto(photo, index)
          }
        })
      }
      .columnsTemplate('1fr 1fr 1fr')
      .rowsGap(12)
      .columnsGap(12)
      .width('90%')
      .height(300)
      .scrollBar(BarState.Auto)
      
      // 全选/取消全选按钮
      Button(this.selectedIndices.length === this.markedPhotos.length ? '取消全选' : '全选')
        .fontSize(14)
        .fontColor('#007AFF')
        .backgroundColor('rgba(0,122,255,0.1)')
        .borderRadius(20)
        .padding({ left: 20, right: 20, top: 8, bottom: 8 })
        .margin({ top: 20 })
        .onClick(() => this.toggleSelectAll())
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
  }
  
  /**
   * 可选择的照片项
   */
  @Builder
  private buildSelectablePhoto(photo: PhotoModel, index: number) {
    Stack() {
      Image(photo.uri)
        .width('100%')
        .height(100)
        .objectFit(ImageFit.Cover)
        .borderRadius(8)
      
      // 选中状态指示器
      if (this.selectedIndices.includes(index)) {
        // 已选中 - 显示取消选择
        Column() {
          Text('✓')
            .fontSize(20)
            .fontColor(Color.White)
            .fontWeight(FontWeight.Bold)
        }
        .width('100%')
        .height('100%')
        .backgroundColor('rgba(255, 59, 48, 0.8)')
        .borderRadius(8)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      } else {
        // 未选中 - 显示半透明遮罩（表示默认会删除）
        Column() {
          Text('将删除')
            .fontSize(12)
            .fontColor(Color.White)
            .fontWeight(FontWeight.Medium)
        }
        .width('100%')
        .height('100%')
        .backgroundColor('rgba(0, 0, 0, 0.5)')
        .borderRadius(8)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      }
    }
    .width('100%')
    .height(100)
    .onClick(() => {
      this.toggleSelection(index);
    })
  }
  
  /**
   * 现代操作按钮
   */
  @Builder
  private buildModernActionButtons() {
    Column() {
      // 取消按钮
      Button('取消')
        .fontSize(16)
        .fontColor(Color.White)
        .backgroundColor('rgba(255,255,255,0.2)')
        .borderRadius(25)
        .width('80%')
        .padding({ top: 16, bottom: 16 })
        .margin({ bottom: 16 })
        .scale({ x: this.buttonScale, y: this.buttonScale })
        .animation({
          duration: 150,
          curve: Curve.EaseInOut
        })
        .onClick(() => this.animateButtonPress(() => {
          this.goBackToSelection();
        }))
      
      // 确认删除按钮
      Button(`确认删除 ${this.actualDeleteCount} 张照片`)
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor(Color.White)
        .backgroundColor('#FF3B30')
        .borderRadius(25)
        .width('80%')
        .padding({ top: 16, bottom: 16 })
        .scale({ x: this.buttonScale, y: this.buttonScale })
        .animation({
          duration: 150,
          curve: Curve.EaseInOut
        })
        .enabled(this.markedPhotos.length > 0)
        .onClick(() => this.animateButtonPress(async () => {
          await this.executeDelete();
        }))
    }
    .width('100%')
    .padding({ bottom: 80 })
    .opacity(this.fadeInOpacity)
    .translate({ x: 0, y: this.slideUpOffset })
    .animation({
      duration: 800,
      curve: Curve.EaseInOut
    })
  }
  
  /**
   * 构建手动删除引导视图
   */
  @Builder
  private buildManualDeleteGuideView() {
    Column() {
      // 图标和标题
      Text('📱')
        .fontSize(48)
        .margin({ bottom: 20 })
      
      Text('需要手动删除照片')
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor('#333333')
        .margin({ bottom: 15 })
      
      // 说明文字
      Text('由于HarmonyOS系统安全限制，应用无法直接删除系统照片。\n请按照以下步骤手动删除：')
        .fontSize(14)
        .fontColor('#666666')
        .textAlign(TextAlign.Center)
        .margin({ bottom: 30 })
        .lineHeight(20)
      
      // 操作步骤
      Column() {
        this.buildStepItem('1', '打开系统相册应用')
        this.buildStepItem('2', '找到并选中要删除的照片')
        this.buildStepItem('3', '点击删除按钮确认删除')
        this.buildStepItem('4', '返回本应用继续使用')
      }
      .width('100%')
      .margin({ bottom: 30 })
      
      // 照片列表
      if (this.markedPhotos.length > 0) {
        Column() {
          Text(`需要删除的照片 (${this.markedPhotos.length}张)：`)
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor('#333333')
            .margin({ bottom: 10 })
          
          List() {
            ForEach(this.markedPhotos, (photo: PhotoModel, index: number) => {
              ListItem() {
                this.buildPhotoListItem(photo, index + 1)
              }
            })
          }
          .width('100%')
          .height(200)
          .scrollBar(BarState.Auto)
        }
        .width('100%')
        .padding({ left: 20, right: 20 })
      }
    }
    .width('100%')
    .layoutWeight(1)
    .padding({ top: 40 })
    .justifyContent(FlexAlign.Start)
    .alignItems(HorizontalAlign.Center)
  }
  
  /**
   * 构建操作步骤项
   */
  @Builder
  private buildStepItem(stepNumber: string, stepText: string) {
    Row() {
      // 步骤编号
      Text(stepNumber)
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor(Color.White)
        .width(28)
        .height(28)
        .backgroundColor('#007AFF')
        .borderRadius(14)
        .textAlign(TextAlign.Center)
      
      // 步骤文字
      Text(stepText)
        .fontSize(14)
        .fontColor('#333333')
        .margin({ left: 12 })
        .layoutWeight(1)
    }
    .width('100%')
    .padding({ left: 20, right: 20 })
    .margin({ bottom: 15 })
    .alignItems(VerticalAlign.Center)
  }
  
  /**
   * 构建照片列表项
   */
  @Builder
  private buildPhotoListItem(photo: PhotoModel, index: number) {
    Row() {
      // 缩略图
      Image(photo.uri)
        .width(40)
        .height(40)
        .objectFit(ImageFit.Cover)
        .borderRadius(4)
      
      // 照片信息
      Column() {
        Text(photo.displayName)
          .fontSize(14)
          .fontColor('#333333')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        
        Text(`照片 ${index}`)
          .fontSize(12)
          .fontColor('#999999')
          .margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: 10 })
    }
    .width('100%')
    .padding({ left: 10, right: 10, top: 8, bottom: 8 })
    .backgroundColor('#FFFFFF')
    .borderRadius(8)
    .margin({ bottom: 5 })
    .alignItems(VerticalAlign.Center)
  }
  
  /**
   * 构建手动删除操作栏
   */
  @Builder
  private buildManualDeleteActionBar() {
    Column() {
      Divider()
        .color('#E0E0E0')
      
      Row() {
        // 打开相册按钮 (模拟，实际可能需要调用系统相册)
        Button('打开相册')
          .fontSize(16)
          .fontColor('#007AFF')
          .backgroundColor('#E3F2FD')
          .borderRadius(25)
          .padding({ left: 20, right: 20, top: 12, bottom: 12 })
          .onClick(() => {
            console.info('用户点击打开相册按钮')
            // 这里可以尝试调用系统相册应用，但可能需要特定的API
            // 目前只显示提示信息
          })
        
        Blank()
        
        // 完成按钮
        Button('我已完成删除')
          .fontSize(16)
          .fontColor(Color.White)
          .backgroundColor('#34C759')
          .borderRadius(25)
          .padding({ left: 20, right: 20, top: 12, bottom: 12 })
          .onClick(() => {
            console.info('用户确认已完成手动删除')
            this.goBackToSelection()
          })
      }
      .width('100%')
      .padding({ left: 15, right: 15, top: 15, bottom: 15 })
    }
    .backgroundColor(Color.White)
  }


  /**
   * 错误提示
   */
  @Builder
  private buildErrorToast() {
    Column() {
      Text(this.deleteErrorMessage)
        .fontSize(14)
        .fontColor(Color.White)
        .textAlign(TextAlign.Center)
        .lineHeight(20)
        .maxLines(3)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width('90%')
    .padding({ left: 20, right: 20, top: 16, bottom: 16 })
    .backgroundColor('#FF3B30')
    .borderRadius(12)
    .position({ x: '5%', y: 100 })
    .zIndex(100)
    .shadow({ radius: 8, color: 'rgba(0,0,0,0.3)' })
  }
  
  /**
   * 按钮点击动画
   */
  private animateButtonPress(callback: () => void): void {
    // 按下动画
    this.buttonScale = 0.95;
    
    setTimeout(() => {
      // 恢复动画
      this.buttonScale = 1;
      
      // 执行回调
      callback();
    }, 150);
  }
}