import { PermissionService } from '../services/PermissionService';
import { PhotoService, DeleteResult, BatchInfo, DeleteInfo } from '../services/PhotoService';
import { PerformanceService } from '../services/PerformanceService';
import { PhotoModel, PhotoStatus } from '../models/PhotoModel';
import { LoadingComponent } from '../common/LoadingComponent';
import { EmptyComponent } from '../common/EmptyComponent';
import { ImageOptimizer } from '../utils/ImageOptimizer';
import { GestureUtils } from '../utils/GestureUtils';
import { AnimationUtils } from '../utils/AnimationUtils';
import { GestureState, GestureDirection, GestureAction } from '../models/GestureModel';
import router from '@ohos.router';
import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';

/**
 * 照片选择页面
 * 负责显示照片和处理用户的手势操作
 */
@Entry
@Component
struct PhotoSelectionPage {
  // 状态变量
  @State private isLoading: boolean = true;
  @State private photos: PhotoModel[] = [];
  @State private currentIndex: number = 0;
  @State private errorMessage: string = '';
  @State private processedCount: number = 0;
  @State private markedDeleteCount: number = 0;
  
  // 分批加载状态
  @State private currentBatchInfo: string = '';
  @State private isLoadingNextBatch: boolean = false;
  
  // 手势状态
  @State private gestureState: GestureState = {
    startX: 0, startY: 0, deltaX: 0, deltaY: 0,
    direction: GestureDirection.NONE, progress: 0, 
    isActive: false, velocity: 0
  };
  @State private isGestureAnimating: boolean = false;
  
  // 动画状态
  @State private actionButtonsScale: number = 1;
  @State private actionButtonsOpacity: number = 1;
  @State private statusBarOpacity: number = 1;
  
  // 权限对话框状态
  @State private isPermissionDialogShowing: boolean = false;
  
  // 新手指导状态
  @State private showTutorial: boolean = false;
  @State private tutorialStep: number = 1; // 1: 下滑保留, 2: 左滑删除, 3: 点击完成
  @State private tutorialOpacity: number = 0;
  
  // 服务实例
  private permissionService = PermissionService.getInstance();
  private photoService = PhotoService.getInstance();
  private imageOptimizer = ImageOptimizer.getInstance();
  private performanceService = PerformanceService.getInstance();
  
  async aboutToAppear(): Promise<void> {
    // 设置权限对话框回调
    this.permissionService.setPermissionDialogCallback((hide: boolean) => {
      this.isPermissionDialogShowing = hide;
    });
    
    // 页面初始化在onPageShow中进行，确保权限已经被授予
    console.info('PhotoSelectionPage aboutToAppear');
  }
  
  onPageShow(): void {
    console.info('PhotoSelectionPage onPageShow - 开始初始化');
    
    // 延迟执行确保页面完全就绪
    setTimeout(() => {
      this.refreshPage();
    }, 100);
  }
  
  /**
   * 刷新页面 - 检查缓存变化并更新显示
   */
  private async refreshPage(): Promise<void> {
    // 如果是首次加载或者服务未初始化，进行完整初始化
    if (this.photos.length === 0 || !this.photoService) {
      console.info('首次加载，进行完整初始化');
      await this.initializePage();
      return;
    }
    
    try {
      // 检查是否有最近的删除操作
      const lastDeleteInfo = this.photoService.getLastDeleteInfo();
      
      if (lastDeleteInfo && Date.now() - lastDeleteInfo.deletionTime < 5000) {
        // 5秒内的删除操作，进行智能位置恢复
        console.info('检测到最近的删除操作，进行智能恢复');
        await this.handlePostDeletionRestore(lastDeleteInfo);
        this.photoService.clearLastDeleteInfo(); // 清除已处理的信息
      } else {
        // 常规刷新逻辑
        await this.performRegularRefresh();
      }
    } catch (error) {
      console.error('刷新页面失败:', JSON.stringify(error));
      // 如果刷新失败，不做处理，保持当前状态
    }
  }
  
  /**
   * 常规刷新逻辑（原有功能）
   */
  private async performRegularRefresh(): Promise<void> {
    // 检查缓存是否有变化
    console.info('检查照片缓存是否有更新');
    const currentPhotos = await this.photoService.getCurrentBatchPhotos();
    
    if (currentPhotos.length !== this.photos.length) {
      console.info(`照片数量发生变化：${this.photos.length} -> ${currentPhotos.length}，更新显示`);
      this.photos = currentPhotos;
      
      // 如果照片被全部删除，重置当前索引
      if (this.photos.length === 0) {
        this.currentIndex = 0;
        console.info('所有照片已删除，重置索引');
      } else if (this.currentIndex >= this.photos.length) {
        this.currentIndex = this.photos.length - 1;
        console.info(`当前索引超出范围，调整为：${this.currentIndex}`);
      }
    } else {
      // 数量相同，检查内容是否相同
      const isDifferent = currentPhotos.some((photo, index) => 
        index >= this.photos.length || photo.uri !== this.photos[index].uri
      );
      
      if (isDifferent) {
        console.info('照片内容发生变化，更新显示');
        this.photos = currentPhotos;
      } else {
        console.info('照片缓存无变化，跳过更新');
      }
    }
  }
  
  /**
   * 处理删除后的智能恢复
   */
  private async handlePostDeletionRestore(deleteInfo: DeleteInfo): Promise<void> {
    console.info('开始删除后的智能恢复操作:', deleteInfo);
    
    // 更新照片列表
    this.photos = await this.photoService.getCurrentBatchPhotos();
    console.info(`更新后照片数量: ${this.photos.length}`);
    
    if (this.photos.length === 0) {
      // 所有照片都被删除
      this.currentIndex = 0;
      console.info('所有照片已删除，重置索引到 0');
      return;
    }
    
    // 智能计算恢复位置
    let newIndex = this.calculateOptimalIndex(deleteInfo);
    
    // 确保索引有效
    newIndex = Math.max(0, Math.min(newIndex, this.photos.length - 1));
    this.currentIndex = newIndex;
    
    console.info(`智能恢复完成: 原索引 ${deleteInfo.originalIndex} -> 新索引 ${this.currentIndex}, 删除数量 ${deleteInfo.deletedCount}`);
    
    // 预加载下一张照片
    this.preloadNextPhoto();
    
    // 重新初始化手势监听器
    this.reinitializeGestureHandlers();
  }
  
  /**
   * 计算最优恢复位置
   */
  private calculateOptimalIndex(deleteInfo: DeleteInfo): number {
    const originalIndex = deleteInfo.originalIndex || this.currentIndex;
    const deletedIndices = deleteInfo.deletedIndices;
    
    console.info(`计算最优位置: 原始位置=${originalIndex}, 删除位置=${deletedIndices}`);
    
    // 计算有多少删除的照片在当前位置之前
    const deletedBeforeCurrent = deletedIndices.filter(index => index <= originalIndex).length;
    
    // 新位置 = 原位置 - 在当前位置之前删除的照片数量
    let newIndex = originalIndex - deletedBeforeCurrent;
    
    // 如果计算结果为负数，设置为 0
    if (newIndex < 0) {
      newIndex = 0;
    }
    
    console.info(`位置计算结果: ${originalIndex} - ${deletedBeforeCurrent} = ${newIndex}`);
    
    return newIndex;
  }
  
  /**
   * 重新初始化手势处理器
   */
  private reinitializeGestureHandlers(): void {
    console.info('重新初始化手势处理器');
    
    // 重置手势状态
    this.gestureState = {
      startX: 0, startY: 0, deltaX: 0, deltaY: 0,
      direction: GestureDirection.NONE, progress: 0,
      isActive: false, velocity: 0
    };
    
    // 重置动画状态
    this.isGestureAnimating = false;
    
    // 确保当前照片有效
    if (this.photos.length > 0) {
      console.info(`手势初始化完成，当前位置: ${this.currentIndex}, 照片数量: ${this.photos.length}`);
      this.preloadNextPhoto();
    } else {
      console.warn('没有照片可供手势操作');
    }
  }

  /**
   * 页面初始化
   */
  private async initializePage(): Promise<void> {
    // 防止重复初始化
    if (this.photos.length > 0 && !this.isLoading) {
      console.info('页面已经初始化，跳过');
      return;
    }
    
    this.isLoading = true;
    this.errorMessage = '';
    
    try {
      console.info('开始初始化照片删除应用...');
      
      const context = getContext(this) as common.UIAbilityContext;
      
      // 初始化PermissionService用于权限管理
      this.permissionService.setContext(context);
      
      // 检查权限状态
      const hasPermissions = await this.permissionService.checkPhotoPermissions();
      
      if (!hasPermissions) {
        console.info('缺少照片权限，申请权限...');
        
        // 申请权限（这里会自动隐藏UI，确保对话框可见）
        const permissionGranted = await this.permissionService.requestPhotoPermissions();
        
        if (!permissionGranted) {
          console.warn('用户拒绝了照片权限');
          this.errorMessage = '需要照片访问权限才能使用此功能';
          this.isLoading = false;
          return;
        }
      }
      
      console.info('权限检查通过，初始化PhotoService...');
      
      // 初始化PhotoService（已切换到直接访问模式）
      await this.photoService.initialize(context);
      
      // 加载照片数据到界面
      await this.loadPhotos();
      
      console.info('初始化完成，照片已开始加载');
      
    } catch (error) {
      console.error('初始化失败:', JSON.stringify(error));
      this.errorMessage = '初始化失败，请重试';
      this.isLoading = false;
    }
  }
  

  
  /**
   * 加载照片列表
   */
  private async loadPhotos(): Promise<void> {
    try {
      this.isLoading = true;
      const startTime = Date.now();
      
      this.photos = await this.photoService.getAllPhotos();
      
      // 重置计数器
      this.currentIndex = 0;
      this.processedCount = 0;
      this.markedDeleteCount = 0;
      
      const loadTime = Date.now() - startTime;
      this.performanceService.recordPhotoLoadTime(loadTime);
      
      if (this.photos.length === 0) {
        // 检查是否是权限问题
        if (this.errorMessage.includes('权限') || this.errorMessage.includes('permission')) {
          // 权限问题，显示权限申请提示
          console.warn('照片访问权限被拒绝');
        } else {
          // 正常加载中
          this.errorMessage = '';
          console.info('等待照片加载...');
        }
      } else {
        this.errorMessage = '';
        
        // 更新批次信息
        const batchInfo = this.photoService.getBatchInfo();
        if (batchInfo.totalPhotos > 0) {
          this.currentBatchInfo = `第 ${batchInfo.currentBatch}/${batchInfo.totalBatches} 批 (共${batchInfo.totalPhotos}张)`;
        }
        
        console.info(`成功加载 ${this.photos.length} 张照片，耗时 ${loadTime}ms`);
        // 预加载第一张照片
        this.preloadNextPhoto();
        
        // 初始化手势处理器
        this.reinitializeGestureHandlers();
        
        // 更新缓存统计
        const cacheStats = this.imageOptimizer.getCacheStats();
        this.performanceService.updateCacheHitRate(cacheStats.hitRate);
      }
    } catch (error) {
      const err = error as Error;
      const errorMsg = err.message || '未知错误';
      this.errorMessage = '加载照片失败: ' + errorMsg;
      console.error('加载照片出错:', JSON.stringify(error));
    } finally {
      this.isLoading = false;
      
      // 检查是否需要显示新手指导
      this.checkFirstTimeUser();
    }
  }
  
  /**
   * 检查是否是首次使用
   */
  private async checkFirstTimeUser(): Promise<void> {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const prefs = preferences.getPreferencesSync(context, { name: 'tutorial_prefs' });
      
      const hasSeenTutorial = prefs.getSync('has_seen_tutorial', false) as boolean;
      
      if (!hasSeenTutorial && this.photos.length > 0) {
        // 首次使用且有照片，显示新手指导
        console.info('首次使用，显示新手指导');
        this.showTutorial = true;
        this.startTutorial();
      }
    } catch (error) {
      console.error('检查首次使用状态失败:', JSON.stringify(error));
    }
  }
  
  /**
   * 开始新手指导
   */
  private startTutorial(): void {
    this.tutorialStep = 1;
    this.tutorialOpacity = 0;
    
    // 渐入动画
    setTimeout(() => {
      this.tutorialOpacity = 1;
    }, 300);
  }
  
  /**
   * 下一步指导或跳过
   */
  private nextTutorialStep(): void {
    if (this.tutorialStep >= 3) {
      // 完成指导
      this.completeTutorial();
    } else {
      // 下一步
      this.tutorialStep++;
    }
  }
  
  /**
   * 完成新手指导
   */
  private async completeTutorial(): Promise<void> {
    try {
      // 淡出动画
      this.tutorialOpacity = 0;
      
      setTimeout(() => {
        this.showTutorial = false;
      }, 300);
      
      // 保存已看过指导的状态
      const context = getContext(this) as common.UIAbilityContext;
      const prefs = preferences.getPreferencesSync(context, { name: 'tutorial_prefs' });
      prefs.putSync('has_seen_tutorial', true);
      prefs.flush();
      
      console.info('新手指导完成，状态已保存');
    } catch (error) {
      console.error('保存指导状态失败:', JSON.stringify(error));
      // 即使保存失败，也要隐藏指导
      this.showTutorial = false;
    }
  }
  
  /**
   * 获取当前照片
   */
  private getCurrentPhoto(): PhotoModel | null {
    return this.currentIndex < this.photos.length ? this.photos[this.currentIndex] : null;
  }
  
  /**
   * 标记当前照片删除
   */
  private markCurrentPhotoDelete(): void {
    if (this.currentIndex < this.photos.length) {
      const photo = this.photos[this.currentIndex];
      if (photo.status === PhotoStatus.UNPROCESSED) {
        photo.status = PhotoStatus.MARKED_DELETE;
        this.markedDeleteCount++;
        this.processedCount++;
      }
      this.moveToNextPhoto();
    }
  }
  
  /**
   * 保留当前照片
   */
  private keepCurrentPhoto(): void {
    if (this.currentIndex < this.photos.length) {
      const photo = this.photos[this.currentIndex];
      if (photo.status === PhotoStatus.UNPROCESSED) {
        photo.status = PhotoStatus.KEPT;
        this.processedCount++;
      }
      this.moveToNextPhoto();
    }
  }
  
  /**
   * 移动到下一张照片
   */
  private async moveToNextPhoto(): Promise<void> {
    if (this.currentIndex < this.photos.length - 1) {
      this.currentIndex++;
      // 预加载下一张照片
      this.preloadNextPhoto();
    } else {
      // 当前批次处理完成，检查是否还有更多照片
      if (this.photoService.hasMorePhotos()) {
        await this.loadNextBatch();
      } else {
        // 所有照片处理完成
        this.showCompletionPage();
      }
    }
  }

  /**
   * 加载下一批照片
   */
  private async loadNextBatch(): Promise<void> {
    try {
      this.isLoadingNextBatch = true;
      console.info('当前批次处理完成，正在加载下一批照片...');
      
      const nextBatch = await this.photoService.getNextBatch();
      
      if (nextBatch.length > 0) {
        // 添加新的照片到当前数组
        this.photos = [...this.photos, ...nextBatch];
        
        // 更新批次信息
        const batchInfo = this.photoService.getBatchInfo();
        this.currentBatchInfo = `第 ${batchInfo.currentBatch}/${batchInfo.totalBatches} 批 (共${batchInfo.totalPhotos}张)`;
        
        // 继续处理下一张照片
        this.currentIndex++;
        this.preloadNextPhoto();
        
        console.info(`成功加载第 ${batchInfo.currentBatch} 批照片，共 ${nextBatch.length} 张`);
      } else {
        // 没有更多照片了
        this.showCompletionPage();
      }
      
    } catch (error) {
      console.error('加载下一批照片失败:', JSON.stringify(error));
      const err = error as Error;
      this.errorMessage = '加载下一批照片失败: ' + (err.message || '未知错误');
    } finally {
      this.isLoadingNextBatch = false;
    }
  }
  
  /**
   * 预加载下一张照片
   */
  private preloadNextPhoto(): void {
    const nextIndex = this.currentIndex + 1;
    if (nextIndex < this.photos.length) {
      const nextPhoto = this.photos[nextIndex];
      // 异步预加载，不阻塞UI
      this.imageOptimizer.preloadImage(nextPhoto.uri).catch((error: Error) => {
        console.warn('预加载照片失败:', JSON.stringify(error));
      });
    }
  }
  
  /**
   * 手势开始处理
   */
  private onGestureStart(event: GestureEvent): void {
    if (this.isGestureAnimating) return;
    
    console.info('手势开始');
    this.gestureState = {
      startX: event.fingerList[0].globalX,
      startY: event.fingerList[0].globalY,
      deltaX: 0,
      deltaY: 0,
      direction: GestureDirection.NONE,
      progress: 0,
      isActive: true,
      velocity: 0
    };
  }
  
  /**
   * 手势更新处理
   */
  private onGestureUpdate(event: GestureEvent): void {
    if (!this.gestureState.isActive || this.isGestureAnimating) return;
    
    const updateStartTime = Date.now();
    
    const currentX = event.fingerList[0].globalX;
    const currentY = event.fingerList[0].globalY;
    
    this.gestureState.deltaX = currentX - this.gestureState.startX;
    this.gestureState.deltaY = currentY - this.gestureState.startY;
    
    // 计算方向
    this.gestureState.direction = GestureUtils.calculateDirection(
      this.gestureState.deltaX,
      this.gestureState.deltaY
    );
    
    // 计算进度（模拟屏幕宽度和高度）
    const screenWidth = 360; // 临时值，实际应该从display获取
    const screenHeight = 640; // 临时值，实际应该从display获取
    
    if (this.gestureState.direction === GestureDirection.LEFT || 
        this.gestureState.direction === GestureDirection.RIGHT) {
      this.gestureState.progress = GestureUtils.calculateProgress(
        this.gestureState.deltaX, 
        screenWidth
      );
    } else {
      this.gestureState.progress = GestureUtils.calculateProgress(
        this.gestureState.deltaY, 
        screenHeight
      );
    }
    
    // 记录手势响应时间
    const gestureTime = Date.now() - updateStartTime;
    this.performanceService.recordGestureResponseTime(gestureTime);
    
    console.info(`手势更新: ${this.gestureState.direction}, 进度: ${(this.gestureState.progress * 100).toFixed(1)}%`);
  }
  
  /**
   * 手势结束处理
   */
  private onGestureEnd(event: GestureEvent): void {
    if (!this.gestureState.isActive || this.isGestureAnimating) return;
    
    console.info('手势结束');
    
    const screenWidth = 360; // 临时值
    const screenHeight = 640; // 临时值
    const velocityX = event.velocityX || 0;
    const velocityY = event.velocityY || 0;
    
    let shouldTrigger = false;
    let action = GestureAction.NONE;
    
    // 判断是否触发操作
    if (this.gestureState.direction === GestureDirection.LEFT) {
      shouldTrigger = GestureUtils.shouldTriggerGesture(
        this.gestureState.deltaX, 
        velocityX, 
        screenWidth
      );
      if (shouldTrigger) {
        action = GestureAction.DELETE;
      }
    } else if (this.gestureState.direction === GestureDirection.UP) {
      shouldTrigger = GestureUtils.shouldTriggerGesture(
        this.gestureState.deltaY, 
        velocityY, 
        screenHeight
      );
      if (shouldTrigger) {
        action = GestureAction.KEEP;
      }
    }
    
    if (shouldTrigger) {
      this.executeGestureAction(action);
    } else {
      this.animateBounceBack();
    }
    
    // 重置手势状态
    this.resetGestureState();
  }
  
  /**
   * 执行手势操作
   */
  private executeGestureAction(action: GestureAction): void {
    this.isGestureAnimating = true;
    
    const direction = action === GestureAction.DELETE 
      ? GestureDirection.LEFT 
      : GestureDirection.UP;
    
    console.info(`执行手势操作: ${action}`);
    
    // 播放滑出动画
    AnimationUtils.animatePhotoTransition(direction, () => {
      // 动画完成后执行相应操作
      if (action === GestureAction.DELETE) {
        this.markCurrentPhotoDelete();
      } else if (action === GestureAction.KEEP) {
        this.keepCurrentPhoto();
      }
      
      this.isGestureAnimating = false;
    });
  }
  
  /**
   * 执行回弹动画
   */
  private animateBounceBack(): void {
    this.isGestureAnimating = true;
    
    console.info('执行回弹动画');
    
    AnimationUtils.animateBounceBack(() => {
      this.isGestureAnimating = false;
    });
  }
  
  /**
   * 重置手势状态
   */
  private resetGestureState(): void {
    this.gestureState = {
      startX: 0, startY: 0, deltaX: 0, deltaY: 0,
      direction: GestureDirection.NONE, progress: 0,
      isActive: false, velocity: 0
    };
  }
  
  /**
   * 显示完成页面
   */
  private showCompletionPage(): void {
    console.info(`处理完成: 总计${this.photos.length}张, 删除${this.markedDeleteCount}张`);
    
    // 获取所有标记删除的照片
    const markedPhotos = this.photos.filter(photo => photo.status === PhotoStatus.MARKED_DELETE);
    
    if (markedPhotos.length === 0) {
      console.info('没有标记删除的照片，直接完成');
      return;
    }
    
    // 在跳转前记录当前位置，供删除后恢复使用
    this.photoService.setOriginalIndex(this.currentIndex);
    
    // 导航到完成页面，传递标记删除的照片
    router.pushUrl({
      url: 'pages/PhotoCompletionPage',
      params: {
        markedPhotos: markedPhotos
      }
    }).catch((error: Error) => {
      console.error('导航到完成页面失败:', JSON.stringify(error));
    });
  }
  
  
  build() {
    Stack() {
      // 主要内容区域 - 全屏显示
      Column() {
        // 加载状态或等待照片加载
        if (this.isLoading || this.photos.length === 0) {
          LoadingComponent({ 
            message: '正在加载照片...',
            loadingSize: 48,
            color: Color.White 
          });
        }
        // 错误状态
        else if (this.errorMessage) {
          if (this.errorMessage.includes('权限') || this.errorMessage.includes('permission')) {
            // 权限问题
            EmptyComponent({
              message: '需要照片访问权限',
              description: '请在系统设置中允许访问照片和视频',
              icon: '📷',
              actionText: '打开设置',
              onActionClick: async () => {
                await this.permissionService.openAppSettings();
              }
            });
          } else {
            // 其他错误
            EmptyComponent({
              message: '加载失败',
              description: this.errorMessage,
              icon: '😔',
              actionText: '重试',
              onActionClick: () => this.initializePage()
            });
          }
        }
        // 正常状态 - 显示照片
        else {
          this.buildPhotoView();
        }
      }
      .width('100%')
      .height('100%')
      
      // 顶部状态栏（权限对话框显示时隐藏）
      if (!this.isPermissionDialogShowing) {
        this.buildTopStatusBar()
      }
      
      // 漂浮的操作按钮（权限对话框显示时隐藏）
      if (!this.isPermissionDialogShowing) {
        this.buildFloatingActionButtons()
      }
      
      // 新手指导层
      if (this.showTutorial) {
        this.buildTutorialOverlay()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Black)
  }
  
  /**
   * 新手指导覆盖层
   */
  @Builder
  private buildTutorialOverlay() {
    Column() {
      // 半透明背景
      Column() {
        // 指导内容区域
        Column() {
          // 步骤指示器
          Row() {
            ForEach([1, 2, 3], (step: number) => {
              Circle({ width: 12, height: 12 })
                .fill(this.tutorialStep === step ? Color.White : 'rgba(255,255,255,0.3)')
                .margin({ left: 4, right: 4 })
            })
          }
          .margin({ bottom: 30 })
          
          // 指导图标和文案
          this.buildTutorialContent()
          
          // 跳过按钮
          Button('点击屏幕继续')
            .fontSize(14)
            .fontColor(Color.White)
            .backgroundColor('rgba(255,255,255,0.2)')
            .borderRadius(20)
            .padding({ left: 20, right: 20, top: 8, bottom: 8 })
            .margin({ top: 40 })
            .onClick(() => {
              this.nextTutorialStep();
            })
        }
        .width('80%')
        .padding(40)
        .backgroundColor('rgba(0,0,0,0.85)')
        .borderRadius(20)
        .backdropBlur(20)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .onClick(() => {
        this.nextTutorialStep();
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('rgba(0,0,0,0.7)')
    .zIndex(1000)
    .opacity(this.tutorialOpacity)
    .animation({
      duration: 300,
      curve: Curve.EaseInOut
    })
  }
  
  /**
   * 指导内容
   */
  @Builder
  private buildTutorialContent() {
    Column() {
      if (this.tutorialStep === 1) {
        // 第一步：下滑保留
        Text('⬇️')
          .fontSize(80)
          .margin({ bottom: 20 })
        
        Text('下滑保留照片')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
          .margin({ bottom: 12 })
        
        Text('向下滑动保留当前照片')
          .fontSize(16)
          .fontColor('rgba(255,255,255,0.8)')
          .textAlign(TextAlign.Center)
          .lineHeight(24)
      } else if (this.tutorialStep === 2) {
        // 第二步：左滑删除
        Text('⬅️')
          .fontSize(80)
          .margin({ bottom: 20 })
        
        Text('左滑删除照片')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
          .margin({ bottom: 12 })
        
        Text('向左滑动标记照片删除')
          .fontSize(16)
          .fontColor('rgba(255,255,255,0.8)')
          .textAlign(TextAlign.Center)
          .lineHeight(24)
      } else if (this.tutorialStep === 3) {
        // 第三步：点击完成
        Text('✅')
          .fontSize(80)
          .margin({ bottom: 20 })
        
        Text('点击完成确认删除')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
          .margin({ bottom: 12 })
        
        Text('点击右上角完成按钮\n进入删除确认页面')
          .fontSize(16)
          .fontColor('rgba(255,255,255,0.8)')
          .textAlign(TextAlign.Center)
          .lineHeight(24)
      }
    }
    .alignItems(HorizontalAlign.Center)
  }

  
  /**
   * 构建照片视图 - 极简全屏设计
   */
  @Builder
  private buildPhotoView() {
    // 照片全屏显示
    Stack() {
      if (this.photos.length > 0) {
        Image(this.getCurrentPhoto()?.uri)
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Cover)
          .gesture(
            PanGesture({
              fingers: 1,
              direction: PanDirection.All,
              distance: 10
            })
              .onActionStart((event) => this.onGestureStart(event))
              .onActionUpdate((event) => this.onGestureUpdate(event))
              .onActionEnd((event) => this.onGestureEnd(event))
          )
      }
      
      // 手势指示器
      if (this.gestureState.isActive && this.gestureState.progress > 0) {
        this.buildGestureIndicator();
      }
    }
    .width('100%')
    .height('100%')
  }
  
  /**
   * 构建顶部状态栏
   */
  @Builder 
  private buildTopStatusBar() {
    Row() {
      // 简洁的进度显示
      Text(`${this.currentIndex + 1} / ${this.photos.length}`)
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor(Color.White)
        .padding({ left: 16, right: 16, top: 8, bottom: 8 })
        .backgroundColor('rgba(0,0,0,0.6)')
        .borderRadius(20)
        .backdropBlur(10)
        .opacity(this.statusBarOpacity)
        .animation({
          duration: 300,
          curve: Curve.EaseInOut
        })
      
      Blank()
      
      // 完成按钮（仅在有标记删除时显示）
      if (this.markedDeleteCount > 0) {
        Button(`完成 (${this.markedDeleteCount})`)
          .fontSize(14)
          .fontColor(Color.White)
          .backgroundColor('#FF3B30')
          .borderRadius(20)
          .padding({ left: 16, right: 16, top: 8, bottom: 8 })
          .opacity(this.statusBarOpacity)
          .animation({
            duration: 300,
            curve: Curve.EaseInOut
          })
          .onClick(() => this.animateButtonPress(() => {
            this.showCompletionPage();
          }))
      }
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 60, bottom: 20 })
    .position({ x: 0, y: 0 })
    .zIndex(100)
  }
  
  /**
   * 构建漂浮操作按钮
   */
  @Builder
  private buildFloatingActionButtons() {
    Row() {
      // 左侧 - 保留按钮
      Button('✓')
        .width(64)
        .height(64)
        .borderRadius(32)
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .fontColor(Color.White)
        .backgroundColor('rgba(76, 175, 80, 0.9)')
        .backdropBlur(10)
        .scale({ x: this.actionButtonsScale, y: this.actionButtonsScale })
        .opacity(this.actionButtonsOpacity)
        .animation({
          duration: 200,
          curve: Curve.EaseInOut
        })
        .onClick(() => {
          this.animateButtonPress(() => {
            this.keepCurrentPhoto();
          });
        })
      
      Blank()
      
      // 右侧 - 删除按钮  
      Button('×')
        .width(64)
        .height(64)
        .borderRadius(32)
        .fontSize(28)
        .fontWeight(FontWeight.Bold)
        .fontColor(Color.White)
        .backgroundColor('rgba(255, 59, 48, 0.9)')
        .backdropBlur(10)
        .scale({ x: this.actionButtonsScale, y: this.actionButtonsScale })
        .opacity(this.actionButtonsOpacity)
        .animation({
          duration: 200,
          curve: Curve.EaseInOut
        })
        .onClick(() => {
          this.animateButtonPress(() => {
            this.markCurrentPhotoDelete();
          });
        })
    }
    .width('100%')
    .padding({ left: 40, right: 40, bottom: 60 })
    .position({ x: 0, y: '100%' })
    .translate({ x: 0, y: -120 })
    .zIndex(100)
  }
  
  /**
   * 构建手势指示器
   */
  @Builder
  private buildGestureIndicator() {
    Column() {
      // 方向指示图标
      Text(this.getGestureIcon())
        .fontSize(40)
        .fontColor(Color.White)
        .opacity(this.gestureState.progress)
      
      // 操作提示文本
      Text(this.getGestureText())
        .fontSize(16)
        .fontColor(Color.White)
        .opacity(this.gestureState.progress)
        .margin({ top: 10 })
      
      // 进度条
      Progress({
        value: this.gestureState.progress * 100,
        total: 100,
        type: ProgressType.Linear
      })
        .width(200)
        .height(4)
        .color(this.getGestureColor())
        .backgroundColor('rgba(255,255,255,0.3)')
        .margin({ top: 20 })
        .opacity(this.gestureState.progress)
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }
  
  /**
   * 获取手势图标
   */
  private getGestureIcon(): string {
    switch (this.gestureState.direction) {
      case GestureDirection.LEFT:
        return '🗑️';
      case GestureDirection.UP:
        return '✅';
      default:
        return '👆';
    }
  }
  
  /**
   * 获取手势文本
   */
  private getGestureText(): string {
    switch (this.gestureState.direction) {
      case GestureDirection.LEFT:
        return '删除照片';
      case GestureDirection.UP:
        return '保留照片';
      default:
        return '滑动操作';
    }
  }
  
  /**
   * 获取手势颜色
   */
  private getGestureColor(): ResourceColor {
    switch (this.gestureState.direction) {
      case GestureDirection.LEFT:
        return '#FF3B30'; // 红色 - 删除
      case GestureDirection.UP:
        return '#34C759'; // 绿色 - 保留
      default:
        return Color.White;
    }
  }
  
  /**
   * 按钮点击动画
   */
  private animateButtonPress(callback: () => void): void {
    // 按下动画
    this.actionButtonsScale = 0.9;
    this.actionButtonsOpacity = 0.7;
    
    setTimeout(() => {
      // 恢复动画
      this.actionButtonsScale = 1;
      this.actionButtonsOpacity = 1;
      
      // 执行回调
      callback();
    }, 100);
  }
  
  /**
   * 隐藏UI动画
   */
  private animateHideUI(): void {
    this.statusBarOpacity = 0;
    this.actionButtonsOpacity = 0;
  }
  
  /**
   * 显示UI动画
   */
  private animateShowUI(): void {
    this.statusBarOpacity = 1;
    this.actionButtonsOpacity = 1;
  }
}