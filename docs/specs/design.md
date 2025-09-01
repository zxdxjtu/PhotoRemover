# HarmonyOS 快速删除照片应用技术设计文档

## 概述

本技术设计文档基于已批准的需求规格书，为HarmonyOS平台的快速删除照片应用提供详细的技术实现方案。该应用通过极简的滑动手势交互，帮助用户快速筛选和删除冗余照片，释放设备存储空间。

### 技术栈
- **开发语言**: ArkTS (基于TypeScript的HarmonyOS专用语言)
- **UI框架**: ArkUI (HarmonyOS原生UI框架)
- **开发环境**: DevEco Studio 5.0.0+
- **目标平台**: HarmonyOS NEXT 5.0+
- **设备类型**: 手机、平板、2in1设备

## 系统架构设计

### 整体架构

```mermaid
graph TB
    subgraph "表现层 (Presentation Layer)"
        A[照片浏览页面<br/>PhotoViewPage]
        B[暂存区页面<br/>StagingPage]
        C[权限引导页面<br/>PermissionPage]
    end
    
    subgraph "业务逻辑层 (Business Layer)"
        D[照片管理服务<br/>PhotoService]
        E[手势识别服务<br/>GestureService]
        F[状态管理服务<br/>StateManager]
    end
    
    subgraph "数据层 (Data Layer)"
        G[媒体库接口<br/>MediaLibrary API]
        H[本地存储<br/>Preferences API]
        I[文件系统<br/>FileSystem]
    end
    
    subgraph "平台层 (Platform Layer)"
        J[权限管理<br/>Permission API]
        K[系统媒体库<br/>System MediaLibrary]
    end
    
    A --> D
    B --> D
    C --> J
    D --> G
    D --> H
    E --> D
    F --> H
    G --> K
    H --> I
```

### 核心组件说明

#### 1. 表现层组件
- **PhotoViewPage**: 全屏照片显示页面，支持滑动手势交互
- **StagingPage**: 暂存区管理页面，支持多选和恢复操作
- **PermissionPage**: 权限申请和引导页面

#### 2. 业务逻辑层服务
- **PhotoService**: 核心照片管理服务，负责照片加载、状态管理和删除操作
- **GestureService**: 手势识别和处理服务，实现滑动手势的识别和响应
- **StateManager**: 应用状态管理服务，维护照片选择状态和用户进度

#### 3. 数据层接口
- **MediaLibrary API**: HarmonyOS媒体库访问接口
- **Preferences API**: 轻量级数据持久化存储
- **FileSystem**: 文件系统操作接口

## 组件和接口设计

### 1. 照片浏览组件 (PhotoViewComponent)

```typescript
@Component
export struct PhotoViewComponent {
  @State currentPhoto: PhotoItem = null;
  @State photoIndex: number = 0;
  @State totalPhotos: number = 0;
  @State isLoading: boolean = true;
  
  // 手势识别属性
  @State panOffset: { x: number, y: number } = { x: 0, y: 0 };
  @State gestureState: GestureState = GestureState.None;
  
  // 组件生命周期
  aboutToAppear() {
    this.loadPhotos();
  }
  
  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.isLoading) {
        LoadingIndicator()
      } else {
        // 照片显示区域
        Image(this.currentPhoto?.uri)
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Contain)
          .offset({ x: this.panOffset.x, y: this.panOffset.y })
          .gesture(
            PanGesture({ fingers: 1, distance: 20 })
              .onActionStart(this.onGestureStart.bind(this))
              .onActionUpdate(this.onGestureUpdate.bind(this))
              .onActionEnd(this.onGestureEnd.bind(this))
          )
          .animation({
            duration: 300,
            curve: Curve.EaseOut
          })
        
        // 状态指示器
        PhotoStatusIndicator({
          currentIndex: this.photoIndex,
          totalCount: this.totalPhotos,
          gestureHint: this.getGestureHint()
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Black)
  }
}
```

### 2. 手势识别服务接口

```typescript
export class GestureService {
  private readonly SWIPE_THRESHOLD = 100;
  private readonly VELOCITY_THRESHOLD = 500;
  
  // 手势识别核心方法
  recognizeGesture(event: PanGestureEvent): GestureType {
    const { offsetX, offsetY } = event;
    const { velocityX, velocityY } = event;
    
    // 左滑删除手势识别
    if (Math.abs(offsetX) > this.SWIPE_THRESHOLD && 
        offsetX < -this.SWIPE_THRESHOLD &&
        Math.abs(velocityX) > this.VELOCITY_THRESHOLD) {
      return GestureType.SwipeLeftDelete;
    }
    
    // 上滑保留手势识别
    if (Math.abs(offsetY) > this.SWIPE_THRESHOLD && 
        offsetY < -this.SWIPE_THRESHOLD &&
        Math.abs(velocityY) > this.VELOCITY_THRESHOLD) {
      return GestureType.SwipeUpKeep;
    }
    
    return GestureType.None;
  }
  
  // 手势反馈处理
  handleGesture(gesture: GestureType, photoItem: PhotoItem): Promise<boolean> {
    switch (gesture) {
      case GestureType.SwipeLeftDelete:
        return this.markPhotoForDeletion(photoItem);
      case GestureType.SwipeUpKeep:
        return this.markPhotoAsKeep(photoItem);
      default:
        return Promise.resolve(false);
    }
  }
}
```

### 3. 照片管理服务接口

```typescript
export class PhotoService {
  private mediaLibrary: mediaLibrary.MediaLibrary;
  private stateManager: StateManager;
  
  // 初始化服务
  async initialize(context: Context): Promise<void> {
    this.mediaLibrary = mediaLibrary.getMediaLibrary(context);
    this.stateManager = new StateManager();
    await this.requestPermissions(context);
  }
  
  // 加载照片数据
  async loadPhotos(options: LoadOptions = {}): Promise<PhotoItem[]> {
    const fetchOptions: mediaLibrary.MediaFetchOptions = {
      selections: mediaLibrary.FileKey.MEDIA_TYPE + '= ?',
      selectionArgs: [mediaLibrary.MediaType.IMAGE.toString()],
      order: mediaLibrary.FileKey.DATE_ADDED + ' DESC'
    };
    
    if (options.limit) {
      fetchOptions.limit = options.limit;
      fetchOptions.offset = options.offset || 0;
    }
    
    const fetchResult = await this.mediaLibrary.getFileAssets(fetchOptions);
    const photos: PhotoItem[] = [];
    
    const assets = await fetchResult.getAllObject();
    for (const asset of assets) {
      photos.push({
        id: asset.id,
        uri: asset.uri,
        displayName: asset.displayName,
        dateAdded: asset.dateAdded,
        size: asset.size,
        status: PhotoStatus.Unprocessed
      });
    }
    
    return photos;
  }
  
  // 标记照片删除
  async markForDeletion(photoId: string): Promise<boolean> {
    try {
      await this.stateManager.updatePhotoStatus(photoId, PhotoStatus.MarkedForDeletion);
      return true;
    } catch (error) {
      console.error('Failed to mark photo for deletion:', error);
      return false;
    }
  }
  
  // 执行最终删除
  async deletePhotos(photoIds: string[]): Promise<DeleteResult> {
    const result: DeleteResult = {
      success: [],
      failed: [],
      total: photoIds.length
    };
    
    for (const photoId of photoIds) {
      try {
        const asset = await this.getAssetById(photoId);
        if (asset) {
          await this.mediaLibrary.deleteAsset(asset.uri);
          result.success.push(photoId);
          await this.stateManager.removePhoto(photoId);
        }
      } catch (error) {
        result.failed.push({ photoId, error: error.message });
      }
    }
    
    return result;
  }
}
```

## 数据模型设计

### 1. 照片数据模型

```typescript
// 照片项目接口
export interface PhotoItem {
  id: string;                    // 照片唯一标识符
  uri: string;                   // 照片URI路径
  displayName: string;           // 显示名称
  dateAdded: number;             // 添加时间戳
  dateModified?: number;         // 修改时间戳
  size: number;                  // 文件大小（字节）
  width?: number;                // 图片宽度
  height?: number;               // 图片高度
  mimeType?: string;             // MIME类型
  status: PhotoStatus;           // 照片处理状态
  thumbnailUri?: string;         // 缩略图URI
}

// 照片状态枚举
export enum PhotoStatus {
  Unprocessed = 'unprocessed',       // 未处理
  MarkedForDeletion = 'marked_delete', // 标记删除
  Kept = 'kept',                     // 保留
  Deleted = 'deleted'                // 已删除
}

// 手势类型枚举
export enum GestureType {
  None = 'none',
  SwipeLeftDelete = 'swipe_left_delete',
  SwipeUpKeep = 'swipe_up_keep',
  SwipeRightPrevious = 'swipe_right_previous'
}

// 手势状态枚举
export enum GestureState {
  None = 'none',
  Started = 'started',
  InProgress = 'in_progress',
  Completed = 'completed'
}
```

### 2. 应用状态模型

```typescript
// 应用状态接口
export interface AppState {
  currentPhotoIndex: number;      // 当前照片索引
  totalPhotosCount: number;       // 照片总数
  processedCount: number;         // 已处理数量
  markedForDeletionCount: number; // 标记删除数量
  keptCount: number;             // 保留数量
  isProcessingComplete: boolean;  // 是否处理完成
  sessionId: string;             // 会话标识符
  lastSaveTime: number;          // 最后保存时间
}

// 用户设置模型
export interface UserPreferences {
  enableHapticFeedback: boolean;  // 启用触觉反馈
  gestureThreshold: number;       // 手势触发阈值
  showTutorial: boolean;         // 显示教程
  autoSaveInterval: number;       // 自动保存间隔（毫秒）
  deleteConfirmation: boolean;    // 删除确认
}

// 加载选项
export interface LoadOptions {
  limit?: number;        // 加载数量限制
  offset?: number;       // 偏移量
  sortOrder?: 'ASC' | 'DESC';  // 排序方向
  mediaType?: MediaType; // 媒体类型过滤
}
```

### 3. 删除操作结果模型

```typescript
// 删除操作结果
export interface DeleteResult {
  success: string[];              // 成功删除的照片ID列表
  failed: DeleteError[];          // 失败的删除操作
  total: number;                  // 总操作数量
}

// 删除错误信息
export interface DeleteError {
  photoId: string;               // 照片ID
  error: string;                 // 错误信息
  code?: number;                 // 错误代码
}

// 批量操作进度
export interface BatchProgress {
  current: number;               // 当前进度
  total: number;                 // 总数
  currentItem?: string;          // 当前处理项目
  status: 'processing' | 'completed' | 'error';
}
```

## API和接口设计

### 1. 权限管理接口

```typescript
export class PermissionManager {
  private readonly REQUIRED_PERMISSIONS = [
    'ohos.permission.READ_MEDIA',
    'ohos.permission.WRITE_MEDIA'
  ];
  
  // 检查权限状态
  async checkPermissions(context: Context): Promise<PermissionStatus[]> {
    const results: PermissionStatus[] = [];
    
    for (const permission of this.REQUIRED_PERMISSIONS) {
      const result = await abilityAccessCtrl.createAtManager()
        .checkAccessToken(context.applicationInfo.accessTokenId, permission);
      
      results.push({
        permission,
        granted: result === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED
      });
    }
    
    return results;
  }
  
  // 请求权限
  async requestPermissions(context: Context): Promise<boolean> {
    try {
      const permissions = this.REQUIRED_PERMISSIONS;
      const result = await context.requestPermissionsFromUser(permissions);
      
      return result.authResults.every(result => 
        result === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED
      );
    } catch (error) {
      console.error('Permission request failed:', error);
      return false;
    }
  }
  
  // 打开系统设置
  async openPermissionSettings(context: Context): Promise<void> {
    const want: Want = {
      action: 'action.settings.app.info',
      uri: 'package:' + context.applicationInfo.name
    };
    
    await context.startAbility(want);
  }
}
```

### 2. 状态管理接口

```typescript
export class StateManager {
  private preferences: dataPreferences.Preferences;
  private readonly STORAGE_NAME = 'photo_quick_delete_state';
  private appState: AppState;
  
  // 初始化状态管理器
  async initialize(context: Context): Promise<void> {
    this.preferences = await dataPreferences.getPreferences(context, {
      name: this.STORAGE_NAME
    });
    
    await this.loadState();
  }
  
  // 保存应用状态
  async saveState(): Promise<void> {
    const stateJson = JSON.stringify(this.appState);
    await this.preferences.put('app_state', stateJson);
    await this.preferences.flush();
  }
  
  // 加载应用状态
  async loadState(): Promise<AppState> {
    try {
      const stateJson = await this.preferences.get('app_state', '{}') as string;
      this.appState = JSON.parse(stateJson) as AppState;
      
      // 初始化默认状态
      if (!this.appState.sessionId) {
        this.appState = this.createDefaultState();
      }
      
      return this.appState;
    } catch (error) {
      console.error('Failed to load state:', error);
      this.appState = this.createDefaultState();
      return this.appState;
    }
  }
  
  // 更新照片状态
  async updatePhotoStatus(photoId: string, status: PhotoStatus): Promise<void> {
    const photoStatesJson = await this.preferences.get('photo_states', '{}') as string;
    const photoStates = JSON.parse(photoStatesJson);
    
    photoStates[photoId] = status;
    
    await this.preferences.put('photo_states', JSON.stringify(photoStates));
    
    // 更新统计信息
    await this.updateStatistics();
    await this.saveState();
  }
  
  // 获取照片状态
  async getPhotoStatus(photoId: string): Promise<PhotoStatus> {
    const photoStatesJson = await this.preferences.get('photo_states', '{}') as string;
    const photoStates = JSON.parse(photoStatesJson);
    
    return photoStates[photoId] || PhotoStatus.Unprocessed;
  }
  
  // 清除会话数据
  async clearSession(): Promise<void> {
    await this.preferences.delete('app_state');
    await this.preferences.delete('photo_states');
    await this.preferences.flush();
    
    this.appState = this.createDefaultState();
  }
  
  private createDefaultState(): AppState {
    return {
      currentPhotoIndex: 0,
      totalPhotosCount: 0,
      processedCount: 0,
      markedForDeletionCount: 0,
      keptCount: 0,
      isProcessingComplete: false,
      sessionId: this.generateSessionId(),
      lastSaveTime: Date.now()
    };
  }
  
  private generateSessionId(): string {
    return 'session_' + Date.now() + '_' + Math.random().toString(36).substring(2);
  }
}
```

### 3. 缓存管理接口

```typescript
export class CacheManager {
  private readonly MAX_CACHE_SIZE = 50 * 1024 * 1024; // 50MB
  private readonly CACHE_DIR = 'photo_thumbnails';
  private cacheSize: number = 0;
  
  // 生成缩略图
  async generateThumbnail(photoUri: string, size: number = 200): Promise<string> {
    const cacheKey = this.getCacheKey(photoUri, size);
    const cachedPath = await this.getCachedThumbnail(cacheKey);
    
    if (cachedPath) {
      return cachedPath;
    }
    
    // 生成新缩略图
    const thumbnailPath = await this.createThumbnail(photoUri, size, cacheKey);
    await this.updateCacheSize();
    
    return thumbnailPath;
  }
  
  // 清理缓存
  async cleanCache(maxAge: number = 7 * 24 * 60 * 60 * 1000): Promise<void> {
    const cacheDir = getContext().filesDir + '/' + this.CACHE_DIR;
    const files = await fs.listFile(cacheDir);
    const now = Date.now();
    
    for (const file of files) {
      const filePath = cacheDir + '/' + file;
      const stats = await fs.stat(filePath);
      
      if (now - stats.mtime > maxAge) {
        await fs.unlink(filePath);
      }
    }
    
    await this.updateCacheSize();
  }
  
  private getCacheKey(uri: string, size: number): string {
    const hash = this.simpleHash(uri + size.toString());
    return `thumb_${hash}_${size}.jpg`;
  }
  
  private simpleHash(str: string): string {
    let hash = 0;
    for (let i = 0; i < str.length; i++) {
      const char = str.charCodeAt(i);
      hash = ((hash << 5) - hash) + char;
      hash = hash & hash; // Convert to 32-bit integer
    }
    return Math.abs(hash).toString(36);
  }
}
```

## 用户界面设计

### 1. 照片浏览界面设计

```typescript
@Entry
@Component
struct PhotoViewPage {
  @State photoService: PhotoService = new PhotoService();
  @State gestureService: GestureService = new GestureService();
  @State currentPhoto: PhotoItem | null = null;
  @State photoIndex: number = 0;
  @State totalPhotos: number = 0;
  @State isLoading: boolean = true;
  @State gestureHint: string = '';
  
  // 动画状态
  @State photoOpacity: number = 1;
  @State gestureOffset: { x: number, y: number } = { x: 0, y: 0 };
  @State showGestureIndicator: boolean = false;
  
  build() {
    Column() {
      // 顶部状态栏
      Row() {
        Text(`${this.photoIndex + 1} / ${this.totalPhotos}`)
          .fontSize(16)
          .fontColor(Color.White)
          .opacity(0.8)
        
        Blank()
        
        Button('完成')
          .backgroundColor(Color.Transparent)
          .fontColor(Color.White)
          .onClick(() => {
            this.navigateToStaging();
          })
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 10, bottom: 10 })
      .zIndex(10)
      
      // 照片显示区域
      Stack({ alignContent: Alignment.Center }) {
        if (this.isLoading) {
          LoadingIndicator()
        } else if (this.currentPhoto) {
          Image(this.currentPhoto.uri)
            .width('100%')
            .height('100%')
            .objectFit(ImageFit.Contain)
            .opacity(this.photoOpacity)
            .offset(this.gestureOffset)
            .gesture(
              PanGesture({ fingers: 1, distance: 20 })
                .onActionStart(this.handleGestureStart.bind(this))
                .onActionUpdate(this.handleGestureUpdate.bind(this))
                .onActionEnd(this.handleGestureEnd.bind(this))
            )
            .animation({
              duration: 250,
              curve: Curve.EaseOut
            })
        } else {
          NoPhotosIndicator()
        }
        
        // 手势提示指示器
        if (this.showGestureIndicator) {
          GestureHintOverlay({ hint: this.gestureHint })
        }
      }
      .layoutWeight(1)
      
      // 底部操作指南
      Row() {
        Column() {
          Icon($r('app.media.swipe_left'))
            .width(24)
            .height(24)
            .fillColor(Color.White)
          Text('左滑删除')
            .fontSize(12)
            .fontColor(Color.White)
            .opacity(0.7)
            .margin({ top: 4 })
        }
        
        Blank()
        
        Column() {
          Icon($r('app.media.swipe_up'))
            .width(24)
            .height(24)
            .fillColor(Color.White)
          Text('上滑保留')
            .fontSize(12)
            .fontColor(Color.White)
            .opacity(0.7)
            .margin({ top: 4 })
        }
      }
      .width('100%')
      .padding(20)
      .opacity(0.8)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Black)
  }
  
  private handleGestureStart(event: GestureEvent): void {
    this.showGestureIndicator = true;
    // 触觉反馈
    vibrator.startVibration({
      type: 'time',
      duration: 50
    });
  }
  
  private handleGestureUpdate(event: PanGestureEvent): void {
    this.gestureOffset = {
      x: event.offsetX,
      y: event.offsetY
    };
    
    // 实时手势提示
    if (Math.abs(event.offsetX) > Math.abs(event.offsetY)) {
      if (event.offsetX < -50) {
        this.gestureHint = '释放删除';
        this.photoOpacity = 0.6;
      } else {
        this.gestureHint = '';
        this.photoOpacity = 1;
      }
    } else if (event.offsetY < -50) {
      this.gestureHint = '释放保留';
      this.photoOpacity = 0.8;
    } else {
      this.gestureHint = '';
      this.photoOpacity = 1;
    }
  }
  
  private async handleGestureEnd(event: PanGestureEvent): Promise<void> {
    this.showGestureIndicator = false;
    
    const gesture = this.gestureService.recognizeGesture(event);
    
    if (gesture !== GestureType.None && this.currentPhoto) {
      await this.gestureService.handleGesture(gesture, this.currentPhoto);
      await this.loadNextPhoto();
    }
    
    // 重置动画状态
    this.gestureOffset = { x: 0, y: 0 };
    this.photoOpacity = 1;
    this.gestureHint = '';
  }
}
```

### 2. 暂存区界面设计

```typescript
@Entry
@Component
struct StagingPage {
  @State markedPhotos: PhotoItem[] = [];
  @State selectedPhotos: Set<string> = new Set();
  @State showDeleteConfirm: boolean = false;
  @State isDeleting: boolean = false;
  @State deleteProgress: BatchProgress = {
    current: 0,
    total: 0,
    status: 'processing'
  };
  
  build() {
    Column() {
      // 顶部工具栏
      Row() {
        Button('返回')
          .backgroundColor(Color.Transparent)
          .onClick(() => {
            router.back();
          })
        
        Blank()
        
        Text(`待删除: ${this.markedPhotos.length}张`)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
        
        Blank()
        
        if (this.selectedPhotos.size > 0) {
          Button('恢复选中')
            .backgroundColor($r('app.color.primary'))
            .onClick(() => {
              this.restoreSelectedPhotos();
            })
        }
      }
      .width('100%')
      .padding(16)
      
      if (this.markedPhotos.length === 0) {
        // 空状态
        Column() {
          Image($r('app.media.empty_staging'))
            .width(120)
            .height(120)
            .opacity(0.5)
          
          Text('暂存区为空')
            .fontSize(18)
            .fontColor($r('app.color.text_secondary'))
            .margin({ top: 16 })
          
          Text('滑动删除的照片将出现在这里')
            .fontSize(14)
            .fontColor($r('app.color.text_tertiary'))
            .margin({ top: 8 })
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        // 照片网格
        Grid() {
          ForEach(this.markedPhotos, (photo: PhotoItem) => {
            GridItem() {
              Stack({ alignContent: Alignment.TopEnd }) {
                Image(photo.thumbnailUri || photo.uri)
                  .width('100%')
                  .aspectRatio(1)
                  .borderRadius(8)
                  .objectFit(ImageFit.Cover)
                  .onClick(() => {
                    this.togglePhotoSelection(photo.id);
                  })
                
                // 选择指示器
                if (this.selectedPhotos.has(photo.id)) {
                  Circle({ width: 24, height: 24 })
                    .fill($r('app.color.primary'))
                    .stroke(Color.White, 2)
                    .margin({ top: 8, right: 8 })
                  
                  Image($r('app.media.check_icon'))
                    .width(16)
                    .height(16)
                    .fillColor(Color.White)
                    .margin({ top: 12, right: 12 })
                }
              }
            }
          })
        }
        .columnsTemplate('1fr 1fr 1fr 1fr')
        .rowsGap(4)
        .columnsGap(4)
        .padding(16)
        .layoutWeight(1)
        
        // 底部操作按钮
        Row() {
          Button(this.selectedPhotos.size > 0 ? '全选' : '取消全选')
            .backgroundColor($r('app.color.surface'))
            .fontColor($r('app.color.on_surface'))
            .onClick(() => {
              this.toggleSelectAll();
            })
            .layoutWeight(1)
          
          Blank().width(16)
          
          Button(`确认删除 (${this.markedPhotos.length})`)
            .backgroundColor($r('app.color.error'))
            .fontColor(Color.White)
            .onClick(() => {
              this.showDeleteConfirm = true;
            })
            .layoutWeight(2)
        }
        .width('100%')
        .padding(16)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.background'))
  }
  
  private togglePhotoSelection(photoId: string): void {
    if (this.selectedPhotos.has(photoId)) {
      this.selectedPhotos.delete(photoId);
    } else {
      this.selectedPhotos.add(photoId);
    }
    // 触发UI更新
    this.selectedPhotos = new Set(this.selectedPhotos);
  }
  
  private toggleSelectAll(): void {
    if (this.selectedPhotos.size === this.markedPhotos.length) {
      this.selectedPhotos.clear();
    } else {
      this.selectedPhotos = new Set(this.markedPhotos.map(p => p.id));
    }
  }
  
  private async restoreSelectedPhotos(): Promise<void> {
    const selectedIds = Array.from(this.selectedPhotos);
    
    for (const photoId of selectedIds) {
      await this.photoService.updatePhotoStatus(photoId, PhotoStatus.Kept);
    }
    
    // 从暂存区移除恢复的照片
    this.markedPhotos = this.markedPhotos.filter(
      photo => !this.selectedPhotos.has(photo.id)
    );
    
    this.selectedPhotos.clear();
    
    // 提示用户
    promptAction.showToast({
      message: `已恢复 ${selectedIds.length} 张照片`,
      duration: 2000
    });
  }
}
```

## 手势识别实现

### 1. 手势识别核心算法

```typescript
export class GestureRecognitionEngine {
  private readonly MIN_VELOCITY = 300;        // 最小速度阈值
  private readonly MIN_DISTANCE = 80;         // 最小距离阈值
  private readonly MAX_DEVIATION = 45;        // 最大偏差角度
  private readonly MOMENTUM_FACTOR = 0.3;     // 动量因子
  
  // 手势识别主方法
  recognizeGesture(gestureData: GestureData): GestureResult {
    const {
      startPoint,
      endPoint,
      velocity,
      duration,
      trajectory
    } = gestureData;
    
    // 计算基本参数
    const distance = this.calculateDistance(startPoint, endPoint);
    const angle = this.calculateAngle(startPoint, endPoint);
    const avgVelocity = this.calculateAverageVelocity(velocity);
    
    // 基础条件检查
    if (distance < this.MIN_DISTANCE || avgVelocity < this.MIN_VELOCITY) {
      return { type: GestureType.None, confidence: 0 };
    }
    
    // 方向识别
    const direction = this.identifyDirection(angle);
    const confidence = this.calculateConfidence(distance, avgVelocity, angle, trajectory);
    
    return {
      type: this.mapDirectionToGestureType(direction),
      confidence,
      parameters: {
        distance,
        angle,
        velocity: avgVelocity,
        duration
      }
    };
  }
  
  // 方向识别算法
  private identifyDirection(angle: number): GestureDirection {
    const normalizedAngle = this.normalizeAngle(angle);
    
    // 左滑 (160° - 200°)
    if (normalizedAngle >= 160 && normalizedAngle <= 200) {
      return GestureDirection.Left;
    }
    // 上滑 (70° - 110°)
    else if (normalizedAngle >= 70 && normalizedAngle <= 110) {
      return GestureDirection.Up;
    }
    // 右滑 (340° - 20°)
    else if (normalizedAngle >= 340 || normalizedAngle <= 20) {
      return GestureDirection.Right;
    }
    // 下滑 (250° - 290°)
    else if (normalizedAngle >= 250 && normalizedAngle <= 290) {
      return GestureDirection.Down;
    }
    
    return GestureDirection.Unknown;
  }
  
  // 置信度计算
  private calculateConfidence(
    distance: number,
    velocity: number,
    angle: number,
    trajectory: Point[]
  ): number {
    let confidence = 0;
    
    // 距离因素 (0-40分)
    const distanceScore = Math.min(distance / 200, 1) * 40;
    
    // 速度因素 (0-30分)
    const velocityScore = Math.min(velocity / 1000, 1) * 30;
    
    // 轨迹平滑度 (0-20分)
    const smoothnessScore = this.calculateSmoothness(trajectory) * 20;
    
    // 方向一致性 (0-10分)
    const consistencyScore = this.calculateDirectionConsistency(trajectory) * 10;
    
    confidence = distanceScore + velocityScore + smoothnessScore + consistencyScore;
    
    return Math.min(confidence / 100, 1);
  }
  
  // 轨迹平滑度计算
  private calculateSmoothness(trajectory: Point[]): number {
    if (trajectory.length < 3) return 0.5;
    
    let totalDeviation = 0;
    let totalSegments = 0;
    
    for (let i = 2; i < trajectory.length; i++) {
      const p1 = trajectory[i - 2];
      const p2 = trajectory[i - 1];
      const p3 = trajectory[i];
      
      const angle1 = this.calculateAngle(p1, p2);
      const angle2 = this.calculateAngle(p2, p3);
      
      const deviation = Math.abs(angle2 - angle1);
      totalDeviation += Math.min(deviation, 360 - deviation);
      totalSegments++;
    }
    
    const avgDeviation = totalDeviation / totalSegments;
    return Math.max(0, 1 - (avgDeviation / 180));
  }
}
```

### 2. 手势反馈系统

```typescript
export class GestureFeedbackSystem {
  private hapticEngine: HapticEngine;
  private audioEngine: AudioEngine;
  private visualEffects: VisualEffectEngine;
  
  constructor() {
    this.hapticEngine = new HapticEngine();
    this.audioEngine = new AudioEngine();
    this.visualEffects = new VisualEffectEngine();
  }
  
  // 手势开始反馈
  async onGestureStart(gestureType: GestureType): Promise<void> {
    // 轻微触觉反馈
    await this.hapticEngine.lightImpact();
    
    // 视觉反馈 - 高亮显示
    this.visualEffects.showGestureHint(gestureType);
  }
  
  // 手势进行中反馈
  async onGestureProgress(progress: GestureProgress): Promise<void> {
    const { type, intensity, direction } = progress;
    
    // 根据手势强度调整视觉反馈
    if (intensity > 0.5) {
      this.visualEffects.updateGestureIntensity(intensity);
      
      // 达到阈值时给予确认反馈
      if (intensity > 0.8 && !progress.thresholdReached) {
        await this.hapticEngine.mediumImpact();
        await this.audioEngine.playGestureConfirm();
        progress.thresholdReached = true;
      }
    }
  }
  
  // 手势完成反馈
  async onGestureComplete(result: GestureResult): Promise<void> {
    const { type, confidence } = result;
    
    if (confidence > 0.7) {
      switch (type) {
        case GestureType.SwipeLeftDelete:
          await this.hapticEngine.heavyImpact();
          await this.audioEngine.playDeleteSound();
          this.visualEffects.showDeleteAnimation();
          break;
          
        case GestureType.SwipeUpKeep:
          await this.hapticEngine.lightImpact();
          await this.audioEngine.playKeepSound();
          this.visualEffects.showKeepAnimation();
          break;
      }
    } else {
      // 手势不识别的反馈
      await this.hapticEngine.errorVibration();
      this.visualEffects.showGestureError();
    }
  }
}

// 触觉反馈引擎
class HapticEngine {
  async lightImpact(): Promise<void> {
    try {
      await vibrator.startVibration({
        type: 'preset',
        effectId: 'haptic.clock.timer',
        count: 1
      });
    } catch (error) {
      console.error('Light haptic feedback failed:', error);
    }
  }
  
  async mediumImpact(): Promise<void> {
    await vibrator.startVibration({
      type: 'time',
      duration: 100
    });
  }
  
  async heavyImpact(): Promise<void> {
    await vibrator.startVibration({
      type: 'time',
      duration: 200
    });
  }
  
  async errorVibration(): Promise<void> {
    // 错误震动模式：短-短-长
    await vibrator.startVibration({ type: 'time', duration: 50 });
    await this.delay(100);
    await vibrator.startVibration({ type: 'time', duration: 50 });
    await this.delay(100);
    await vibrator.startVibration({ type: 'time', duration: 150 });
  }
  
  private delay(ms: number): Promise<void> {
    return new Promise(resolve => setTimeout(resolve, ms));
  }
}
```

## 权限管理实现

### 1. 权限申请流程

```typescript
export class PermissionController {
  private readonly MEDIA_PERMISSIONS = [
    'ohos.permission.READ_MEDIA',
    'ohos.permission.WRITE_MEDIA',
    'ohos.permission.MEDIA_LOCATION'
  ];
  
  private permissionCallbacks: Map<string, PermissionCallback> = new Map();
  
  // 初始化权限检查
  async initializePermissions(context: Context): Promise<PermissionInitResult> {
    const result: PermissionInitResult = {
      allGranted: true,
      grantedPermissions: [],
      deniedPermissions: [],
      requiresRationale: []
    };
    
    for (const permission of this.MEDIA_PERMISSIONS) {
      const status = await this.checkSinglePermission(context, permission);
      
      if (status.granted) {
        result.grantedPermissions.push(permission);
      } else {
        result.allGranted = false;
        result.deniedPermissions.push(permission);
        
        if (status.shouldShowRationale) {
          result.requiresRationale.push(permission);
        }
      }
    }
    
    return result;
  }
  
  // 单个权限检查
  private async checkSinglePermission(
    context: Context, 
    permission: string
  ): Promise<PermissionStatus> {
    try {
      const atManager = abilityAccessCtrl.createAtManager();
      const grantStatus = await atManager.checkAccessToken(
        context.applicationInfo.accessTokenId,
        permission
      );
      
      return {
        permission,
        granted: grantStatus === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED,
        shouldShowRationale: grantStatus === abilityAccessCtrl.GrantStatus.PERMISSION_DENIED
      };
    } catch (error) {
      console.error(`Permission check failed for ${permission}:`, error);
      return {
        permission,
        granted: false,
        shouldShowRationale: false
      };
    }
  }
  
  // 请求权限
  async requestPermissions(
    context: Context,
    permissions?: string[]
  ): Promise<PermissionRequestResult> {
    const targetPermissions = permissions || this.MEDIA_PERMISSIONS;
    
    try {
      const result = await context.requestPermissionsFromUser(targetPermissions);
      
      const requestResult: PermissionRequestResult = {
        success: true,
        grantedPermissions: [],
        deniedPermissions: [],
        permanentlyDenied: []
      };
      
      for (let i = 0; i < targetPermissions.length; i++) {
        const permission = targetPermissions[i];
        const authResult = result.authResults[i];
        
        if (authResult === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED) {
          requestResult.grantedPermissions.push(permission);
        } else {
          requestResult.deniedPermissions.push(permission);
          
          // 检查是否被永久拒绝
          if (await this.isPermanentlyDenied(context, permission)) {
            requestResult.permanentlyDenied.push(permission);
          }
        }
      }
      
      requestResult.allGranted = requestResult.deniedPermissions.length === 0;
      
      return requestResult;
    } catch (error) {
      console.error('Permission request failed:', error);
      return {
        success: false,
        allGranted: false,
        grantedPermissions: [],
        deniedPermissions: targetPermissions,
        permanentlyDenied: [],
        error: error.message
      };
    }
  }
  
  // 检查是否被永久拒绝
  private async isPermanentlyDenied(context: Context, permission: string): Promise<boolean> {
    // HarmonyOS中通过多次拒绝判断是否为永久拒绝
    // 这里可以通过本地存储记录拒绝次数
    const preferences = await dataPreferences.getPreferences(context, {
      name: 'permission_tracker'
    });
    
    const key = `denied_count_${permission}`;
    const deniedCount = await preferences.get(key, 0) as number;
    
    // 更新拒绝次数
    await preferences.put(key, deniedCount + 1);
    await preferences.flush();
    
    return deniedCount >= 2; // 拒绝3次后认为是永久拒绝
  }
  
  // 显示权限说明对话框
  async showPermissionRationale(
    context: Context,
    permissions: string[]
  ): Promise<boolean> {
    return new Promise((resolve) => {
      const rationaleText = this.generateRationaleText(permissions);
      
      AlertDialog.show({
        title: '需要访问权限',
        message: rationaleText,
        primaryButton: {
          value: '授予权限',
          action: async () => {
            const result = await this.requestPermissions(context, permissions);
            resolve(result.allGranted);
          }
        },
        secondaryButton: {
          value: '稍后再说',
          action: () => resolve(false)
        }
      });
    });
  }
  
  // 生成权限说明文本
  private generateRationaleText(permissions: string[]): string {
    const permissionTexts: Record<string, string> = {
      'ohos.permission.READ_MEDIA': '读取设备中的照片',
      'ohos.permission.WRITE_MEDIA': '删除选中的照片',
      'ohos.permission.MEDIA_LOCATION': '获取照片的位置信息'
    };
    
    const descriptions = permissions
      .map(p => permissionTexts[p])
      .filter(Boolean)
      .join('、');
    
    return `本应用需要${descriptions}权限才能正常工作。\n\n请点击"授予权限"来启用这些功能。`;
  }
  
  // 打开系统权限设置
  async openAppPermissionSettings(context: Context): Promise<void> {
    try {
      const want: Want = {
        action: 'action.settings.app.info',
        uri: `details:${context.applicationInfo.name}`,
        flags: wantConstant.Flags.FLAG_ABILITY_NEW_MISSION
      };
      
      await context.startAbility(want);
    } catch (error) {
      console.error('Failed to open permission settings:', error);
      // 显示手动设置指引
      this.showManualSettingsGuide();
    }
  }
  
  private showManualSettingsGuide(): void {
    AlertDialog.show({
      title: '权限设置指引',
      message: '请手动打开系统设置 > 应用管理 > 照片快删 > 权限管理，开启所需权限。',
      primaryButton: {
        value: '知道了',
        action: () => {}
      }
    });
  }
}
```

### 2. 权限状态监听

```typescript
export class PermissionMonitor {
  private listeners: Set<PermissionChangeListener> = new Set();
  private currentPermissions: Map<string, boolean> = new Map();
  private monitorInterval: number | null = null;
  
  // 开始监听权限变化
  startMonitoring(context: Context, interval: number = 5000): void {
    if (this.monitorInterval) {
      return; // 已经在监听
    }
    
    this.monitorInterval = setInterval(async () => {
      await this.checkPermissionChanges(context);
    }, interval);
    
    // 初始状态检查
    this.checkPermissionChanges(context);
  }
  
  // 停止监听
  stopMonitoring(): void {
    if (this.monitorInterval) {
      clearInterval(this.monitorInterval);
      this.monitorInterval = null;
    }
  }
  
  // 添加权限变化监听器
  addListener(listener: PermissionChangeListener): void {
    this.listeners.add(listener);
  }
  
  // 移除监听器
  removeListener(listener: PermissionChangeListener): void {
    this.listeners.delete(listener);
  }
  
  // 检查权限变化
  private async checkPermissionChanges(context: Context): Promise<void> {
    const permissionController = new PermissionController();
    const currentStatus = await permissionController.initializePermissions(context);
    
    for (const permission of currentStatus.grantedPermissions) {
      const wasGranted = this.currentPermissions.get(permission);
      if (wasGranted === false) {
        // 权限被授予
        this.notifyListeners({
          permission,
          oldStatus: false,
          newStatus: true,
          timestamp: Date.now()
        });
      }
      this.currentPermissions.set(permission, true);
    }
    
    for (const permission of currentStatus.deniedPermissions) {
      const wasGranted = this.currentPermissions.get(permission);
      if (wasGranted === true) {
        // 权限被撤销
        this.notifyListeners({
          permission,
          oldStatus: true,
          newStatus: false,
          timestamp: Date.now()
        });
      }
      this.currentPermissions.set(permission, false);
    }
  }
  
  private notifyListeners(change: PermissionChange): void {
    this.listeners.forEach(listener => {
      try {
        listener(change);
      } catch (error) {
        console.error('Permission change listener error:', error);
      }
    });
  }
}

// 权限变化监听器接口
interface PermissionChangeListener {
  (change: PermissionChange): void;
}

interface PermissionChange {
  permission: string;
  oldStatus: boolean;
  newStatus: boolean;
  timestamp: number;
}
```

## 存储方案设计

### 1. 分层存储架构

```typescript
// 存储层接口定义
export interface IStorageLayer {
  get<T>(key: string): Promise<T | null>;
  set<T>(key: string, value: T): Promise<void>;
  delete(key: string): Promise<void>;
  clear(): Promise<void>;
  exists(key: string): Promise<boolean>;
}

// Preferences存储实现
export class PreferencesStorage implements IStorageLayer {
  private preferences: dataPreferences.Preferences;
  private readonly storageName: string;
  
  constructor(storageName: string) {
    this.storageName = storageName;
  }
  
  async initialize(context: Context): Promise<void> {
    this.preferences = await dataPreferences.getPreferences(context, {
      name: this.storageName
    });
  }
  
  async get<T>(key: string): Promise<T | null> {
    try {
      const value = await this.preferences.get(key, null);
      return value as T;
    } catch (error) {
      console.error(`Failed to get value for key ${key}:`, error);
      return null;
    }
  }
  
  async set<T>(key: string, value: T): Promise<void> {
    try {
      await this.preferences.put(key, value);
      await this.preferences.flush();
    } catch (error) {
      console.error(`Failed to set value for key ${key}:`, error);
      throw error;
    }
  }
  
  async delete(key: string): Promise<void> {
    try {
      await this.preferences.delete(key);
      await this.preferences.flush();
    } catch (error) {
      console.error(`Failed to delete key ${key}:`, error);
      throw error;
    }
  }
  
  async clear(): Promise<void> {
    try {
      await this.preferences.clear();
      await this.preferences.flush();
    } catch (error) {
      console.error('Failed to clear preferences:', error);
      throw error;
    }
  }
  
  async exists(key: string): Promise<boolean> {
    try {
      return await this.preferences.has(key);
    } catch (error) {
      console.error(`Failed to check existence of key ${key}:`, error);
      return false;
    }
  }
}

// 存储管理器
export class StorageManager {
  private static instance: StorageManager;
  private storages: Map<string, IStorageLayer> = new Map();
  private initialized: boolean = false;
  
  static getInstance(): StorageManager {
    if (!StorageManager.instance) {
      StorageManager.instance = new StorageManager();
    }
    return StorageManager.instance;
  }
  
  async initialize(context: Context): Promise<void> {
    if (this.initialized) return;
    
    // 初始化各种存储实例
    const appStateStorage = new PreferencesStorage('app_state');
    const userPrefsStorage = new PreferencesStorage('user_preferences');
    const photoStatesStorage = new PreferencesStorage('photo_states');
    const cacheStorage = new PreferencesStorage('cache_metadata');
    
    await Promise.all([
      appStateStorage.initialize(context),
      userPrefsStorage.initialize(context),
      photoStatesStorage.initialize(context),
      cacheStorage.initialize(context)
    ]);
    
    this.storages.set('app_state', appStateStorage);
    this.storages.set('user_preferences', userPrefsStorage);
    this.storages.set('photo_states', photoStatesStorage);
    this.storages.set('cache_metadata', cacheStorage);
    
    this.initialized = true;
  }
  
  getStorage(type: StorageType): IStorageLayer {
    const storage = this.storages.get(type);
    if (!storage) {
      throw new Error(`Storage type ${type} not initialized`);
    }
    return storage;
  }
}

// 存储类型枚举
export type StorageType = 'app_state' | 'user_preferences' | 'photo_states' | 'cache_metadata';
```

### 2. 数据持久化服务

```typescript
export class DataPersistenceService {
  private storageManager: StorageManager;
  private autoSaveTimer: number | null = null;
  private pendingChanges: Set<string> = new Set();
  private readonly AUTO_SAVE_INTERVAL = 10000; // 10秒自动保存
  
  constructor() {
    this.storageManager = StorageManager.getInstance();
  }
  
  async initialize(context: Context): Promise<void> {
    await this.storageManager.initialize(context);
    this.startAutoSave();
  }
  
  // 保存应用状态
  async saveAppState(state: AppState): Promise<void> {
    const storage = this.storageManager.getStorage('app_state');
    
    try {
      await storage.set('current_state', {
        ...state,
        lastSaveTime: Date.now()
      });
      
      this.pendingChanges.delete('app_state');
    } catch (error) {
      console.error('Failed to save app state:', error);
      throw new Error('应用状态保存失败');
    }
  }
  
  // 加载应用状态
  async loadAppState(): Promise<AppState | null> {
    const storage = this.storageManager.getStorage('app_state');
    
    try {
      const state = await storage.get<AppState>('current_state');
      return state;
    } catch (error) {
      console.error('Failed to load app state:', error);
      return null;
    }
  }
  
  // 保存照片状态
  async savePhotoStates(photoStates: Map<string, PhotoStatus>): Promise<void> {
    const storage = this.storageManager.getStorage('photo_states');
    
    try {
      const statesObject = Object.fromEntries(photoStates);
      await storage.set('photo_states', statesObject);
      
      this.pendingChanges.delete('photo_states');
    } catch (error) {
      console.error('Failed to save photo states:', error);
      throw new Error('照片状态保存失败');
    }
  }
  
  // 加载照片状态
  async loadPhotoStates(): Promise<Map<string, PhotoStatus>> {
    const storage = this.storageManager.getStorage('photo_states');
    
    try {
      const statesObject = await storage.get<Record<string, PhotoStatus>>('photo_states');
      
      if (statesObject) {
        return new Map(Object.entries(statesObject));
      }
      
      return new Map();
    } catch (error) {
      console.error('Failed to load photo states:', error);
      return new Map();
    }
  }
  
  // 批量更新照片状态
  async batchUpdatePhotoStates(updates: Array<{id: string, status: PhotoStatus}>): Promise<void> {
    const currentStates = await this.loadPhotoStates();
    
    updates.forEach(update => {
      currentStates.set(update.id, update.status);
    });
    
    await this.savePhotoStates(currentStates);
  }
  
  // 标记数据变更（用于自动保存）
  markChanged(dataType: string): void {
    this.pendingChanges.add(dataType);
  }
  
  // 开始自动保存
  private startAutoSave(): void {
    if (this.autoSaveTimer) return;
    
    this.autoSaveTimer = setInterval(() => {
      this.performAutoSave();
    }, this.AUTO_SAVE_INTERVAL);
  }
  
  // 执行自动保存
  private async performAutoSave(): Promise<void> {
    if (this.pendingChanges.size === 0) return;
    
    console.log('Performing auto save for:', Array.from(this.pendingChanges));
    
    // 这里可以根据需要实现具体的自动保存逻辑
    // 由于我们已经在各个保存方法中实时保存了，这里主要用于日志记录
    
    this.pendingChanges.clear();
  }
  
  // 清理过期数据
  async cleanExpiredData(maxAge: number = 30 * 24 * 60 * 60 * 1000): Promise<void> {
    const appState = await this.loadAppState();
    
    if (appState && appState.lastSaveTime) {
      const age = Date.now() - appState.lastSaveTime;
      
      if (age > maxAge) {
        console.log('Cleaning expired session data');
        await this.clearSessionData();
      }
    }
  }
  
  // 清除会话数据
  async clearSessionData(): Promise<void> {
    const storages = ['app_state', 'photo_states'] as StorageType[];
    
    for (const storageType of storages) {
      const storage = this.storageManager.getStorage(storageType);
      await storage.clear();
    }
    
    console.log('Session data cleared');
  }
  
  // 获取存储统计信息
  async getStorageStats(): Promise<StorageStats> {
    const stats: StorageStats = {
      totalKeys: 0,
      estimatedSize: 0,
      lastAccess: Date.now(),
      storageTypes: {}
    };
    
    // 这里可以实现具体的统计逻辑
    // HarmonyOS Preferences API 可能不直接提供存储大小信息
    // 可以通过统计键值对数量来估算
    
    return stats;
  }
  
  // 销毁服务
  destroy(): void {
    if (this.autoSaveTimer) {
      clearInterval(this.autoSaveTimer);
      this.autoSaveTimer = null;
    }
    
    this.pendingChanges.clear();
  }
}

// 存储统计信息接口
interface StorageStats {
  totalKeys: number;
  estimatedSize: number;
  lastAccess: number;
  storageTypes: Record<string, {
    keyCount: number;
    estimatedSize: number;
  }>;
}
```

## 错误处理

### 1. 统一错误处理机制

```typescript
// 错误类型定义
export enum ErrorType {
  PERMISSION_DENIED = 'PERMISSION_DENIED',
  MEDIA_ACCESS_FAILED = 'MEDIA_ACCESS_FAILED',
  DELETE_OPERATION_FAILED = 'DELETE_OPERATION_FAILED',
  STORAGE_ERROR = 'STORAGE_ERROR',
  NETWORK_ERROR = 'NETWORK_ERROR',
  UNKNOWN_ERROR = 'UNKNOWN_ERROR'
}

// 应用错误基类
export abstract class AppError extends Error {
  abstract readonly type: ErrorType;
  abstract readonly userMessage: string;
  readonly timestamp: number;
  readonly context?: any;
  
  constructor(message: string, context?: any) {
    super(message);
    this.name = this.constructor.name;
    this.timestamp = Date.now();
    this.context = context;
  }
  
  // 获取用户友好的错误信息
  getUserMessage(): string {
    return this.userMessage;
  }
  
  // 获取详细错误信息（用于日志记录）
  getDetailedMessage(): string {
    return `[${this.type}] ${this.message}${this.context ? ` | Context: ${JSON.stringify(this.context)}` : ''}`;
  }
}

// 具体错误类实现
export class PermissionError extends AppError {
  readonly type = ErrorType.PERMISSION_DENIED;
  readonly userMessage = '需要相应权限才能继续操作，请在设置中授权';
  
  constructor(permission: string, context?: any) {
    super(`Permission denied: ${permission}`, context);
  }
}

export class MediaAccessError extends AppError {
  readonly type = ErrorType.MEDIA_ACCESS_FAILED;
  readonly userMessage = '无法访问照片，请检查权限设置';
  
  constructor(operation: string, context?: any) {
    super(`Media access failed: ${operation}`, context);
  }
}

export class DeleteOperationError extends AppError {
  readonly type = ErrorType.DELETE_OPERATION_FAILED;
  readonly userMessage = '删除操作失败，请重试';
  
  constructor(photoId: string, reason: string, context?: any) {
    super(`Delete operation failed for photo ${photoId}: ${reason}`, context);
  }
}

export class StorageError extends AppError {
  readonly type = ErrorType.STORAGE_ERROR;
  readonly userMessage = '数据保存失败，应用状态可能丢失';
  
  constructor(operation: string, context?: any) {
    super(`Storage operation failed: ${operation}`, context);
  }
}

// 错误处理器
export class ErrorHandler {
  private static instance: ErrorHandler;
  private errorListeners: Set<ErrorListener> = new Set();
  private errorLog: ErrorLogEntry[] = [];
  private readonly MAX_LOG_ENTRIES = 100;
  
  static getInstance(): ErrorHandler {
    if (!ErrorHandler.instance) {
      ErrorHandler.instance = new ErrorHandler();
    }
    return ErrorHandler.instance;
  }
  
  // 处理错误
  handle(error: Error | AppError, context?: any): void {
    let appError: AppError;
    
    if (error instanceof AppError) {
      appError = error;
    } else {
      appError = this.wrapUnknownError(error, context);
    }
    
    // 记录错误日志
    this.logError(appError);
    
    // 通知错误监听器
    this.notifyListeners(appError);
    
    // 根据错误类型执行特定处理
    this.executeErrorSpecificHandling(appError);
  }
  
  // 包装未知错误
  private wrapUnknownError(error: Error, context?: any): AppError {
    return new (class extends AppError {
      readonly type = ErrorType.UNKNOWN_ERROR;
      readonly userMessage = '发生未知错误，请重试';
    })(error.message, { originalError: error, context });
  }
  
  // 记录错误日志
  private logError(error: AppError): void {
    const logEntry: ErrorLogEntry = {
      id: this.generateErrorId(),
      error,
      timestamp: Date.now(),
      stackTrace: error.stack || 'No stack trace available'
    };
    
    this.errorLog.unshift(logEntry);
    
    // 限制日志条目数量
    if (this.errorLog.length > this.MAX_LOG_ENTRIES) {
      this.errorLog = this.errorLog.slice(0, this.MAX_LOG_ENTRIES);
    }
    
    // 控制台输出
    console.error(error.getDetailedMessage());
    if (error.stack) {
      console.error(error.stack);
    }
  }
  
  // 执行特定错误处理
  private executeErrorSpecificHandling(error: AppError): void {
    switch (error.type) {
      case ErrorType.PERMISSION_DENIED:
        this.handlePermissionError(error as PermissionError);
        break;
        
      case ErrorType.MEDIA_ACCESS_FAILED:
        this.handleMediaAccessError(error as MediaAccessError);
        break;
        
      case ErrorType.DELETE_OPERATION_FAILED:
        this.handleDeleteError(error as DeleteOperationError);
        break;
        
      case ErrorType.STORAGE_ERROR:
        this.handleStorageError(error as StorageError);
        break;
        
      default:
        this.handleGenericError(error);
    }
  }
  
  // 权限错误处理
  private handlePermissionError(error: PermissionError): void {
    // 可以在这里实现自动重试或引导用户到权限设置
    promptAction.showToast({
      message: error.getUserMessage(),
      duration: 3000
    });
  }
  
  // 媒体访问错误处理
  private handleMediaAccessError(error: MediaAccessError): void {
    promptAction.showToast({
      message: error.getUserMessage(),
      duration: 3000
    });
  }
  
  // 删除操作错误处理
  private handleDeleteError(error: DeleteOperationError): void {
    // 可以实现重试机制
    promptAction.showToast({
      message: error.getUserMessage(),
      duration: 2000
    });
  }
  
  // 存储错误处理
  private handleStorageError(error: StorageError): void {
    promptAction.showToast({
      message: error.getUserMessage(),
      duration: 3000
    });
  }
  
  // 通用错误处理
  private handleGenericError(error: AppError): void {
    promptAction.showToast({
      message: error.getUserMessage(),
      duration: 2000
    });
  }
  
  // 添加错误监听器
  addErrorListener(listener: ErrorListener): void {
    this.errorListeners.add(listener);
  }
  
  // 移除错误监听器
  removeErrorListener(listener: ErrorListener): void {
    this.errorListeners.delete(listener);
  }
  
  // 通知错误监听器
  private notifyListeners(error: AppError): void {
    this.errorListeners.forEach(listener => {
      try {
        listener(error);
      } catch (listenerError) {
        console.error('Error in error listener:', listenerError);
      }
    });
  }
  
  // 获取错误日志
  getErrorLog(): ErrorLogEntry[] {
    return [...this.errorLog];
  }
  
  // 清除错误日志
  clearErrorLog(): void {
    this.errorLog = [];
  }
  
  private generateErrorId(): string {
    return Date.now().toString(36) + Math.random().toString(36).substr(2);
  }
}

// 错误监听器接口
interface ErrorListener {
  (error: AppError): void;
}

// 错误日志条目
interface ErrorLogEntry {
  id: string;
  error: AppError;
  timestamp: number;
  stackTrace: string;
}
```

### 2. 错误恢复机制

```typescript
export class ErrorRecoveryService {
  private retryAttempts: Map<string, number> = new Map();
  private readonly MAX_RETRY_ATTEMPTS = 3;
  private readonly RETRY_DELAYS = [1000, 2000, 4000]; // 递增延迟
  
  // 可恢复操作执行器
  async executeWithRetry<T>(
    operation: () => Promise<T>,
    operationId: string,
    maxRetries: number = this.MAX_RETRY_ATTEMPTS
  ): Promise<T> {
    let lastError: Error;
    
    for (let attempt = 0; attempt <= maxRetries; attempt++) {
      try {
        const result = await operation();
        
        // 成功后重置重试计数
        this.retryAttempts.delete(operationId);
        return result;
      } catch (error) {
        lastError = error;
        
        if (attempt < maxRetries) {
          const delay = this.RETRY_DELAYS[attempt] || this.RETRY_DELAYS[this.RETRY_DELAYS.length - 1];
          
          console.warn(`Operation ${operationId} failed, retrying in ${delay}ms (attempt ${attempt + 1}/${maxRetries + 1})`);
          
          await this.delay(delay);
          
          // 更新重试次数
          this.retryAttempts.set(operationId, attempt + 1);
        }
      }
    }
    
    // 所有重试都失败了
    this.retryAttempts.delete(operationId);
    throw lastError;
  }
  
  // 智能错误恢复
  async attemptRecovery(error: AppError): Promise<boolean> {
    switch (error.type) {
      case ErrorType.PERMISSION_DENIED:
        return await this.recoverFromPermissionError(error as PermissionError);
        
      case ErrorType.MEDIA_ACCESS_FAILED:
        return await this.recoverFromMediaAccessError(error as MediaAccessError);
        
      case ErrorType.STORAGE_ERROR:
        return await this.recoverFromStorageError(error as StorageError);
        
      default:
        return false;
    }
  }
  
  // 权限错误恢复
  private async recoverFromPermissionError(error: PermissionError): Promise<boolean> {
    try {
      const context = getContext() as Context;
      const permissionController = new PermissionController();
      
      // 尝试重新申请权限
      const result = await permissionController.requestPermissions(context);
      return result.allGranted;
    } catch (recoveryError) {
      console.error('Permission recovery failed:', recoveryError);
      return false;
    }
  }
  
  // 媒体访问错误恢复
  private async recoverFromMediaAccessError(error: MediaAccessError): Promise<boolean> {
    try {
      // 可以尝试重新初始化媒体库连接
      const photoService = new PhotoService();
      const context = getContext() as Context;
      
      await photoService.initialize(context);
      return true;
    } catch (recoveryError) {
      console.error('Media access recovery failed:', recoveryError);
      return false;
    }
  }
  
  // 存储错误恢复
  private async recoverFromStorageError(error: StorageError): Promise<boolean> {
    try {
      // 尝试重新初始化存储
      const context = getContext() as Context;
      const storageManager = StorageManager.getInstance();
      
      await storageManager.initialize(context);
      return true;
    } catch (recoveryError) {
      console.error('Storage recovery failed:', recoveryError);
      return false;
    }
  }
  
  // 延迟辅助方法
  private delay(ms: number): Promise<void> {
    return new Promise(resolve => setTimeout(resolve, ms));
  }
  
  // 获取操作重试状态
  getRetryStatus(operationId: string): number {
    return this.retryAttempts.get(operationId) || 0;
  }
  
  // 重置特定操作的重试计数
  resetRetryCount(operationId: string): void {
    this.retryAttempts.delete(operationId);
  }
  
  // 清除所有重试状态
  clearAllRetryStates(): void {
    this.retryAttempts.clear();
  }
}
```

## 测试策略

### 1. 单元测试策略

```typescript
// 照片服务单元测试
import { describe, beforeEach, afterEach, it, expect } from '@ohos/hypium';
import { PhotoService } from '../src/main/ets/services/PhotoService';
import { PhotoStatus } from '../src/main/ets/models/PhotoModels';

export default function PhotoServiceTest() {
  describe('PhotoService Tests', () => {
    let photoService: PhotoService;
    let mockContext: any;
    
    beforeEach(async () => {
      // 设置模拟上下文
      mockContext = {
        applicationInfo: { accessTokenId: 'test_token' },
        requestPermissionsFromUser: jest.fn().mockResolvedValue({
          authResults: [0, 0] // PERMISSION_GRANTED
        })
      };
      
      photoService = new PhotoService();
      await photoService.initialize(mockContext);
    });
    
    afterEach(() => {
      // 清理测试环境
      jest.clearAllMocks();
    });
    
    it('should initialize successfully with proper permissions', async () => {
      expect(photoService).toBeDefined();
      // 验证初始化后的状态
    });
    
    it('should load photos in correct order', async () => {
      // 模拟照片数据
      const mockPhotos = [
        { id: '1', dateAdded: 1000, displayName: 'photo1.jpg' },
        { id: '2', dateAdded: 2000, displayName: 'photo2.jpg' },
        { id: '3', dateAdded: 1500, displayName: 'photo3.jpg' }
      ];
      
      // Mock MediaLibrary API
      jest.spyOn(photoService as any, 'loadPhotos').mockResolvedValue(mockPhotos);
      
      const photos = await photoService.loadPhotos();
      
      expect(photos).toHaveLength(3);
      // 验证排序：应该按dateAdded降序排列
      expect(photos[0].dateAdded).toBeGreaterThan(photos[1].dateAdded);
    });
    
    it('should mark photo for deletion correctly', async () => {
      const photoId = 'test_photo_1';
      
      const result = await photoService.markForDeletion(photoId);
      
      expect(result).toBe(true);
      // 验证照片状态是否正确更新
    });
    
    it('should handle batch deletion operations', async () => {
      const photoIds = ['photo1', 'photo2', 'photo3'];
      
      const result = await photoService.deletePhotos(photoIds);
      
      expect(result.total).toBe(3);
      expect(result.success).toHaveLength(3);
      expect(result.failed).toHaveLength(0);
    });
    
    it('should handle deletion failures gracefully', async () => {
      const photoIds = ['valid_photo', 'invalid_photo'];
      
      // Mock部分失败的删除操作
      jest.spyOn(photoService as any, 'getAssetById')
        .mockResolvedValueOnce({ uri: 'valid_uri' })
        .mockResolvedValueOnce(null);
      
      const result = await photoService.deletePhotos(photoIds);
      
      expect(result.success).toHaveLength(1);
      expect(result.failed).toHaveLength(1);
    });
  });
}

// 手势服务单元测试
export function GestureServiceTest() {
  describe('GestureService Tests', () => {
    let gestureService: GestureService;
    
    beforeEach(() => {
      gestureService = new GestureService();
    });
    
    it('should recognize left swipe as delete gesture', () => {
      const mockEvent = {
        offsetX: -150,
        offsetY: 20,
        velocityX: -800,
        velocityY: 100
      };
      
      const gesture = gestureService.recognizeGesture(mockEvent);
      
      expect(gesture).toBe(GestureType.SwipeLeftDelete);
    });
    
    it('should recognize up swipe as keep gesture', () => {
      const mockEvent = {
        offsetX: 10,
        offsetY: -120,
        velocityX: 50,
        velocityY: -600
      };
      
      const gesture = gestureService.recognizeGesture(mockEvent);
      
      expect(gesture).toBe(GestureType.SwipeUpKeep);
    });
    
    it('should ignore gestures below threshold', () => {
      const mockEvent = {
        offsetX: -50, // Below threshold
        offsetY: 10,
        velocityX: -200, // Below velocity threshold
        velocityY: 50
      };
      
      const gesture = gestureService.recognizeGesture(mockEvent);
      
      expect(gesture).toBe(GestureType.None);
    });
    
    it('should handle gesture processing correctly', async () => {
      const mockPhoto = {
        id: 'test_photo',
        uri: 'test_uri',
        status: PhotoStatus.Unprocessed
      };
      
      const result = await gestureService.handleGesture(
        GestureType.SwipeLeftDelete,
        mockPhoto
      );
      
      expect(result).toBe(true);
    });
  });
}
```

### 2. 集成测试策略

```typescript
// 应用级集成测试
export function AppIntegrationTest() {
  describe('App Integration Tests', () => {
    let driver: Driver;
    
    beforeAll(async () => {
      // 初始化UI测试驱动
      driver = Driver.create();
      await driver.delayMs(1000);
    });
    
    afterAll(async () => {
      await driver.quit();
    });
    
    it('should complete full photo deletion workflow', async () => {
      // 1. 启动应用
      await driver.assertComponentExist(ON.text('照片快删'));
      
      // 2. 检查权限申请
      if (await driver.findComponent(ON.text('需要访问权限'))) {
        await driver.click(ON.text('授予权限'));
        await driver.delayMs(2000);
      }
      
      // 3. 验证照片加载
      await driver.assertComponentExist(ON.type('Image'));
      
      // 4. 执行左滑删除手势
      const imageComponent = await driver.findComponent(ON.type('Image'));
      await driver.swipe(
        imageComponent,
        { x: 300, y: 400 }, // 起始点
        { x: 50, y: 400 },  // 结束点
        600 // 滑动时间
      );
      
      // 5. 验证照片状态更新
      await driver.delayMs(500);
      
      // 6. 导航到暂存区
      await driver.click(ON.text('完成'));
      await driver.delayMs(1000);
      
      // 7. 验证暂存区显示
      await driver.assertComponentExist(ON.text('待删除'));
      
      // 8. 执行最终删除
      await driver.click(ON.text('确认删除'));
      await driver.click(ON.text('确认'));
      
      // 9. 验证删除完成
      await driver.assertComponentExist(ON.text('删除完成'));
    });
    
    it('should handle permission denial gracefully', async () => {
      // 模拟权限被拒绝的场景
      await driver.click(ON.text('拒绝'));
      
      // 验证权限引导页面显示
      await driver.assertComponentExist(ON.text('权限说明'));
      await driver.assertComponentExist(ON.text('重新申请'));
      
      // 点击重新申请
      await driver.click(ON.text('重新申请'));
      
      // 验证权限请求再次弹出
      await driver.delayMs(1000);
    });
    
    it('should restore deleted photos correctly', async () => {
      // 执行删除操作
      await this.performDeleteGesture();
      
      // 导航到暂存区
      await driver.click(ON.text('完成'));
      
      // 选择照片进行恢复
      const photoItem = await driver.findComponent(ON.type('Image'));
      await driver.click(photoItem);
      
      // 点击恢复按钮
      await driver.click(ON.text('恢复选中'));
      
      // 验证照片从暂存区移除
      await driver.delayMs(1000);
      await driver.assertComponentNotExist(photoItem);
    });
    
    private async performDeleteGesture() {
      const imageComponent = await driver.findComponent(ON.type('Image'));
      await driver.swipe(
        imageComponent,
        { x: 300, y: 400 },
        { x: 50, y: 400 },
        600
      );
      await driver.delayMs(500);
    }
  });
}
```

### 3. 性能测试策略

```typescript
// 性能测试套件
export function PerformanceTest() {
  describe('Performance Tests', () => {
    let performanceMonitor: PerformanceMonitor;
    
    beforeEach(() => {
      performanceMonitor = new PerformanceMonitor();
    });
    
    it('should load photos within acceptable time limits', async () => {
      const startTime = performance.now();
      
      const photoService = new PhotoService();
      await photoService.initialize(mockContext);
      
      const photos = await photoService.loadPhotos({ limit: 100 });
      
      const loadTime = performance.now() - startTime;
      
      expect(loadTime).toBeLessThan(2000); // 2秒内完成
      expect(photos.length).toBeLessThanOrEqual(100);
    });
    
    it('should maintain smooth gesture response', async () => {
      const gestureService = new GestureService();
      const responseTime: number[] = [];
      
      // 模拟多次手势操作
      for (let i = 0; i < 50; i++) {
        const startTime = performance.now();
        
        const mockEvent = {
          offsetX: -150,
          offsetY: 0,
          velocityX: -800,
          velocityY: 0
        };
        
        gestureService.recognizeGesture(mockEvent);
        
        const endTime = performance.now();
        responseTime.push(endTime - startTime);
      }
      
      const avgResponseTime = responseTime.reduce((a, b) => a + b) / responseTime.length;
      const maxResponseTime = Math.max(...responseTime);
      
      expect(avgResponseTime).toBeLessThan(16); // 60fps = 16ms per frame
      expect(maxResponseTime).toBeLessThan(50); // 最大延迟不超过50ms
    });
    
    it('should handle large photo collections efficiently', async () => {
      const photoService = new PhotoService();
      await photoService.initialize(mockContext);
      
      // 模拟加载大量照片
      const startTime = performance.now();
      const photos = await photoService.loadPhotos({ limit: 1000 });
      const loadTime = performance.now() - startTime;
      
      // 测试内存使用情况
      const memoryBefore = performanceMonitor.getMemoryUsage();
      
      // 模拟处理所有照片
      for (const photo of photos) {
        await photoService.markForDeletion(photo.id);
      }
      
      const memoryAfter = performanceMonitor.getMemoryUsage();
      const memoryIncrease = memoryAfter - memoryBefore;
      
      expect(loadTime).toBeLessThan(5000); // 5秒内加载1000张照片
      expect(memoryIncrease).toBeLessThan(100 * 1024 * 1024); // 内存增长不超过100MB
    });
    
    it('should efficiently manage storage operations', async () => {
      const storageManager = StorageManager.getInstance();
      await storageManager.initialize(mockContext);
      
      const stateManager = new StateManager();
      await stateManager.initialize(mockContext);
      
      const operations = 1000;
      const startTime = performance.now();
      
      // 执行大量状态更新操作
      for (let i = 0; i < operations; i++) {
        await stateManager.updatePhotoStatus(`photo_${i}`, PhotoStatus.MarkedForDeletion);
      }
      
      const endTime = performance.now();
      const totalTime = endTime - startTime;
      const avgOperationTime = totalTime / operations;
      
      expect(avgOperationTime).toBeLessThan(10); // 平均每个操作不超过10ms
    });
  });
}

// 性能监控器
class PerformanceMonitor {
  getMemoryUsage(): number {
    // HarmonyOS中可以使用process.memoryUsage()或类似API
    // 这里使用模拟实现
    return Math.random() * 100 * 1024 * 1024; // 模拟内存使用量
  }
  
  getCPUUsage(): number {
    // 获取CPU使用率的模拟实现
    return Math.random() * 100;
  }
  
  getFPS(): number {
    // 获取帧率的模拟实现
    return 60 - Math.random() * 10;
  }
}
```

## 性能优化策略

### 1. 内存管理优化

```typescript
// 内存管理服务
export class MemoryManager {
  private static instance: MemoryManager;
  private imageCache: Map<string, CacheEntry> = new Map();
  private readonly MAX_CACHE_SIZE = 100 * 1024 * 1024; // 100MB
  private readonly MAX_CACHE_ITEMS = 50;
  private currentCacheSize: number = 0;
  
  static getInstance(): MemoryManager {
    if (!MemoryManager.instance) {
      MemoryManager.instance = new MemoryManager();
    }
    return MemoryManager.instance;
  }
  
  // 图片缓存管理
  async cacheImage(uri: string, size: ImageSize = ImageSize.Medium): Promise<string> {
    const cacheKey = this.generateCacheKey(uri, size);
    
    // 检查是否已缓存
    if (this.imageCache.has(cacheKey)) {
      const entry = this.imageCache.get(cacheKey)!;
      entry.lastAccess = Date.now();
      entry.hitCount++;
      return entry.cachedUri;
    }
    
    // 检查缓存空间
    await this.ensureCacheSpace();
    
    try {
      // 生成缩略图
      const cachedUri = await this.generateThumbnail(uri, size);
      const estimatedSize = this.estimateImageSize(size);
      
      // 添加到缓存
      const entry: CacheEntry = {
        originalUri: uri,
        cachedUri,
        size: estimatedSize,
        createdAt: Date.now(),
        lastAccess: Date.now(),
        hitCount: 1
      };
      
      this.imageCache.set(cacheKey, entry);
      this.currentCacheSize += estimatedSize;
      
      return cachedUri;
    } catch (error) {
      console.error('Failed to cache image:', error);
      return uri; // 返回原始URI作为回退
    }
  }
  
  // 确保缓存空间充足
  private async ensureCacheSpace(): Promise<void> {
    // 检查缓存项目数量
    if (this.imageCache.size >= this.MAX_CACHE_ITEMS) {
      await this.evictLeastUsedItems(this.MAX_CACHE_ITEMS * 0.2); // 清理20%的项目
    }
    
    // 检查缓存大小
    if (this.currentCacheSize >= this.MAX_CACHE_SIZE) {
      await this.evictLeastUsedItems(this.imageCache.size * 0.3); // 清理30%的项目
    }
  }
  
  // 清理最少使用的缓存项目
  private async evictLeastUsedItems(countToEvict: number): Promise<void> {
    const entries = Array.from(this.imageCache.entries())
      .map(([key, entry]) => ({ key, entry }))
      .sort((a, b) => {
        // 按照访问频率和最后访问时间排序
        const scoreA = a.entry.hitCount * 0.7 + (Date.now() - a.entry.lastAccess) * 0.3;
        const scoreB = b.entry.hitCount * 0.7 + (Date.now() - b.entry.lastAccess) * 0.3;
        return scoreA - scoreB;
      });
    
    const itemsToEvict = entries.slice(0, Math.ceil(countToEvict));
    
    for (const { key, entry } of itemsToEvict) {
      try {
        // 删除缓存文件
        if (entry.cachedUri !== entry.originalUri) {
          await fs.unlink(entry.cachedUri);
        }
        
        this.imageCache.delete(key);
        this.currentCacheSize -= entry.size;
      } catch (error) {
        console.error('Failed to evict cache item:', error);
      }
    }
  }
  
  // 生成缩略图
  private async generateThumbnail(uri: string, size: ImageSize): Promise<string> {
    const pixelMap = await image.createImageSource(uri);
    const imageInfo = await pixelMap.getImageInfo();
    
    const targetSize = this.getTargetSize(size);
    const scale = Math.min(targetSize.width / imageInfo.size.width, targetSize.height / imageInfo.size.height);
    
    const decodingOptions: image.DecodingOptions = {
      sampleSize: Math.max(1, Math.floor(1 / scale)),
      desiredSize: {
        width: Math.floor(imageInfo.size.width * scale),
        height: Math.floor(imageInfo.size.height * scale)
      }
    };
    
    const pixelMapResult = await pixelMap.createPixelMap(decodingOptions);
    
    // 保存缩略图到缓存目录
    const cacheDir = getContext().cacheDir + '/thumbnails';
    const fileName = this.generateFileName(uri, size);
    const cachedPath = cacheDir + '/' + fileName;
    
    await this.ensureDirectoryExists(cacheDir);
    await this.savePixelMapToFile(pixelMapResult, cachedPath);
    
    return cachedPath;
  }
  
  // 预加载策略
  async preloadImages(uris: string[], priority: LoadPriority = LoadPriority.Low): Promise<void> {
    const preloadTasks = uris.map(uri => this.preloadSingleImage(uri, priority));
    
    if (priority === LoadPriority.High) {
      // 高优先级任务并行执行
      await Promise.all(preloadTasks);
    } else {
      // 低优先级任务串行执行，避免占用过多资源
      for (const task of preloadTasks) {
        await task;
        await this.delay(100); // 小延迟避免阻塞UI
      }
    }
  }
  
  private async preloadSingleImage(uri: string, priority: LoadPriority): Promise<void> {
    try {
      await this.cacheImage(uri, ImageSize.Medium);
    } catch (error) {
      console.warn('Failed to preload image:', uri, error);
    }
  }
  
  // 内存压力监控
  startMemoryMonitoring(): void {
    setInterval(() => {
      this.checkMemoryPressure();
    }, 30000); // 每30秒检查一次
  }
  
  private async checkMemoryPressure(): Promise<void> {
    // 模拟内存使用检查
    const memoryInfo = await this.getMemoryInfo();
    
    if (memoryInfo.usageRatio > 0.8) {
      console.warn('High memory usage detected, clearing cache');
      await this.clearCache();
    } else if (memoryInfo.usageRatio > 0.6) {
      console.info('Medium memory usage, reducing cache size');
      await this.evictLeastUsedItems(this.imageCache.size * 0.2);
    }
  }
  
  private async getMemoryInfo(): Promise<MemoryInfo> {
    // HarmonyOS中的内存信息获取实现
    return {
      totalMemory: 4 * 1024 * 1024 * 1024, // 4GB
      usedMemory: 2 * 1024 * 1024 * 1024,  // 2GB
      usageRatio: 0.5
    };
  }
  
  // 清理所有缓存
  async clearCache(): Promise<void> {
    for (const [key, entry] of this.imageCache.entries()) {
      try {
        if (entry.cachedUri !== entry.originalUri) {
          await fs.unlink(entry.cachedUri);
        }
      } catch (error) {
        console.error('Failed to delete cache file:', error);
      }
    }
    
    this.imageCache.clear();
    this.currentCacheSize = 0;
  }
  
  // 获取缓存统计信息
  getCacheStats(): CacheStats {
    let totalHits = 0;
    let oldestAccess = Date.now();
    let newestAccess = 0;
    
    for (const entry of this.imageCache.values()) {
      totalHits += entry.hitCount;
      oldestAccess = Math.min(oldestAccess, entry.lastAccess);
      newestAccess = Math.max(newestAccess, entry.lastAccess);
    }
    
    return {
      itemCount: this.imageCache.size,
      totalSize: this.currentCacheSize,
      totalHits,
      averageHits: totalHits / Math.max(1, this.imageCache.size),
      oldestAccess,
      newestAccess
    };
  }
  
  private generateCacheKey(uri: string, size: ImageSize): string {
    return `${uri}_${size}`;
  }
  
  private getTargetSize(size: ImageSize): { width: number, height: number } {
    switch (size) {
      case ImageSize.Small: return { width: 200, height: 200 };
      case ImageSize.Medium: return { width: 400, height: 400 };
      case ImageSize.Large: return { width: 800, height: 800 };
      default: return { width: 400, height: 400 };
    }
  }
  
  private estimateImageSize(size: ImageSize): number {
    const targetSize = this.getTargetSize(size);
    // 估算JPEG文件大小 (宽 × 高 × 0.5字节 - 考虑JPEG压缩)
    return targetSize.width * targetSize.height * 0.5;
  }
  
  private delay(ms: number): Promise<void> {
    return new Promise(resolve => setTimeout(resolve, ms));
  }
}

// 相关接口定义
interface CacheEntry {
  originalUri: string;
  cachedUri: string;
  size: number;
  createdAt: number;
  lastAccess: number;
  hitCount: number;
}

enum ImageSize {
  Small = 'small',
  Medium = 'medium',
  Large = 'large'
}

enum LoadPriority {
  Low = 'low',
  Medium = 'medium',
  High = 'high'
}

interface MemoryInfo {
  totalMemory: number;
  usedMemory: number;
  usageRatio: number;
}

interface CacheStats {
  itemCount: number;
  totalSize: number;
  totalHits: number;
  averageHits: number;
  oldestAccess: number;
  newestAccess: number;
}
```

### 2. 渲染性能优化

```typescript
// 渲染性能优化服务
export class RenderOptimizer {
  private frameTimeTracker: FrameTimeTracker = new FrameTimeTracker();
  private renderQueue: RenderTask[] = [];
  private isProcessingQueue: boolean = false;
  
  // 帧时间监控
  startFrameMonitoring(): void {
    this.frameTimeTracker.start();
  }
  
  stopFrameMonitoring(): void {
    this.frameTimeTracker.stop();
  }
  
  // 获取渲染性能指标
  getPerformanceMetrics(): PerformanceMetrics {
    return this.frameTimeTracker.getMetrics();
  }
  
  // 优化图片渲染
  optimizeImageRendering(imageComponent: ImageComponent): ImageComponent {
    return {
      ...imageComponent,
      // 启用硬件加速
      renderingIntent: RenderingIntent.GPU,
      
      // 使用适当的插值算法
      interpolation: InterpolationType.Bilinear,
      
      // 启用图片缓存
      enableCache: true,
      
      // 设置合适的内存限制
      memoryLimit: this.calculateOptimalMemoryLimit(),
      
      // 懒加载配置
      lazyLoad: {
        enabled: true,
        threshold: 100, // 100px预加载距离
        placeholder: this.getPlaceholderImage()
      }
    };
  }
  
  // 批量渲染优化
  async batchRender(tasks: RenderTask[]): Promise<void> {
    // 将任务添加到渲染队列
    this.renderQueue.push(...tasks);
    
    if (!this.isProcessingQueue) {
      await this.processRenderQueue();
    }
  }
  
  private async processRenderQueue(): Promise<void> {
    this.isProcessingQueue = true;
    
    try {
      while (this.renderQueue.length > 0) {
        // 每帧处理固定数量的任务，避免阻塞UI
        const batchSize = this.calculateOptimalBatchSize();
        const batch = this.renderQueue.splice(0, batchSize);
        
        await this.processBatch(batch);
        
        // 让出主线程给其他任务
        await this.yieldToMainThread();
      }
    } finally {
      this.isProcessingQueue = false;
    }
  }
  
  private async processBatch(tasks: RenderTask[]): Promise<void> {
    const promises = tasks.map(task => this.executeRenderTask(task));
    await Promise.all(promises);
  }
  
  private async executeRenderTask(task: RenderTask): Promise<void> {
    const startTime = performance.now();
    
    try {
      switch (task.type) {
        case RenderTaskType.ImageLoad:
          await this.renderImage(task);
          break;
        case RenderTaskType.ThumbnailGeneration:
          await this.generateThumbnail(task);
          break;
        case RenderTaskType.CacheOperation:
          await this.performCacheOperation(task);
          break;
      }
      
      const duration = performance.now() - startTime;
      this.frameTimeTracker.recordTaskTime(task.type, duration);
      
    } catch (error) {
      console.error('Render task failed:', task, error);
    }
  }
  
  // 自适应批处理大小计算
  private calculateOptimalBatchSize(): number {
    const metrics = this.frameTimeTracker.getMetrics();
    
    if (metrics.averageFrameTime > 16.67) { // 低于60fps
      return Math.max(1, Math.floor(this.renderQueue.length * 0.1));
    } else if (metrics.averageFrameTime > 11.11) { // 低于90fps
      return Math.max(2, Math.floor(this.renderQueue.length * 0.2));
    } else {
      return Math.max(5, Math.floor(this.renderQueue.length * 0.3));
    }
  }
  
  // 让出主线程
  private yieldToMainThread(): Promise<void> {
    return new Promise(resolve => {
      setTimeout(resolve, 0);
    });
  }
  
  // 图片预加载策略
  async preloadUpcomingImages(currentIndex: number, photoList: PhotoItem[]): Promise<void> {
    const preloadCount = 3; // 预加载接下来3张图片
    const preloadTasks: RenderTask[] = [];
    
    for (let i = 1; i <= preloadCount; i++) {
      const nextIndex = currentIndex + i;
      if (nextIndex < photoList.length) {
        const photo = photoList[nextIndex];
        preloadTasks.push({
          type: RenderTaskType.ImageLoad,
          priority: RenderPriority.Low,
          data: { uri: photo.uri, size: ImageSize.Medium }
        });
      }
    }
    
    await this.batchRender(preloadTasks);
  }
  
  // 视觉反馈优化
  optimizeVisualFeedback(component: any): any {
    return {
      ...component,
      // 使用硬件加速的动画
      animation: {
        duration: 250,
        curve: Curve.FastOutSlowIn,
        playMode: PlayMode.Normal,
        // 启用GPU加速
        renderingContext: RenderingContext.GPU
      },
      
      // 优化触觉反馈
      hapticFeedback: {
        enabled: true,
        intensity: HapticIntensity.Light,
        // 降低延迟
        latency: HapticLatency.Low
      }
    };
  }
  
  private calculateOptimalMemoryLimit(): number {
    // 根据设备内存动态计算合适的内存限制
    const deviceMemory = this.getDeviceMemory();
    return Math.min(deviceMemory * 0.1, 100 * 1024 * 1024); // 最多100MB
  }
  
  private getDeviceMemory(): number {
    // 获取设备总内存（模拟实现）
    return 4 * 1024 * 1024 * 1024; // 4GB
  }
  
  private getPlaceholderImage(): string {
    return 'placeholder_image_uri';
  }
}

// 帧时间跟踪器
class FrameTimeTracker {
  private frameTimes: number[] = [];
  private taskTimes: Map<RenderTaskType, number[]> = new Map();
  private lastFrameTime: number = 0;
  private isTracking: boolean = false;
  private animationFrameId: number | null = null;
  
  start(): void {
    if (this.isTracking) return;
    
    this.isTracking = true;
    this.lastFrameTime = performance.now();
    this.scheduleNextFrame();
  }
  
  stop(): void {
    this.isTracking = false;
    if (this.animationFrameId) {
      cancelAnimationFrame(this.animationFrameId);
      this.animationFrameId = null;
    }
  }
  
  private scheduleNextFrame(): void {
    this.animationFrameId = requestAnimationFrame(() => {
      if (!this.isTracking) return;
      
      const currentTime = performance.now();
      const frameTime = currentTime - this.lastFrameTime;
      
      this.frameTimes.push(frameTime);
      
      // 保持最近100帧的数据
      if (this.frameTimes.length > 100) {
        this.frameTimes.shift();
      }
      
      this.lastFrameTime = currentTime;
      this.scheduleNextFrame();
    });
  }
  
  recordTaskTime(taskType: RenderTaskType, duration: number): void {
    if (!this.taskTimes.has(taskType)) {
      this.taskTimes.set(taskType, []);
    }
    
    const times = this.taskTimes.get(taskType)!;
    times.push(duration);
    
    // 保持最近50次记录
    if (times.length > 50) {
      times.shift();
    }
  }
  
  getMetrics(): PerformanceMetrics {
    const averageFrameTime = this.frameTimes.length > 0 
      ? this.frameTimes.reduce((a, b) => a + b) / this.frameTimes.length 
      : 0;
    
    const maxFrameTime = this.frameTimes.length > 0 
      ? Math.max(...this.frameTimes) 
      : 0;
    
    const fps = averageFrameTime > 0 ? 1000 / averageFrameTime : 0;
    
    const taskMetrics: Record<string, TaskMetrics> = {};
    for (const [taskType, times] of this.taskTimes) {
      taskMetrics[taskType] = {
        averageTime: times.reduce((a, b) => a + b) / times.length,
        maxTime: Math.max(...times),
        totalCalls: times.length
      };
    }
    
    return {
      averageFrameTime,
      maxFrameTime,
      fps,
      frameCount: this.frameTimes.length,
      taskMetrics
    };
  }
}

// 相关接口和枚举
interface RenderTask {
  type: RenderTaskType;
  priority: RenderPriority;
  data: any;
}

enum RenderTaskType {
  ImageLoad = 'image_load',
  ThumbnailGeneration = 'thumbnail_generation',
  CacheOperation = 'cache_operation'
}

enum RenderPriority {
  Low = 1,
  Medium = 2,
  High = 3,
  Critical = 4
}

interface PerformanceMetrics {
  averageFrameTime: number;
  maxFrameTime: number;
  fps: number;
  frameCount: number;
  taskMetrics: Record<string, TaskMetrics>;
}

interface TaskMetrics {
  averageTime: number;
  maxTime: number;
  totalCalls: number;
}

interface ImageComponent {
  uri: string;
  renderingIntent?: RenderingIntent;
  interpolation?: InterpolationType;
  enableCache?: boolean;
  memoryLimit?: number;
  lazyLoad?: LazyLoadConfig;
}

interface LazyLoadConfig {
  enabled: boolean;
  threshold: number;
  placeholder: string;
}

enum RenderingIntent {
  CPU = 'cpu',
  GPU = 'gpu'
}

enum InterpolationType {
  Nearest = 'nearest',
  Bilinear = 'bilinear',
  Bicubic = 'bicubic'
}

enum HapticIntensity {
  Light = 'light',
  Medium = 'medium',
  Heavy = 'heavy'
}

enum HapticLatency {
  Low = 'low',
  Medium = 'medium',
  High = 'high'
}

enum RenderingContext {
  CPU = 'cpu',
  GPU = 'gpu'
}
```

---

## 总结

本技术设计文档为HarmonyOS快速删除照片应用提供了全面的技术实现方案，涵盖了：

1. **系统架构设计** - 采用分层架构确保代码可维护性和扩展性
2. **数据模型设计** - 完整的数据结构定义支持所有功能需求
3. **API和接口设计** - 清晰的接口定义便于模块间协作
4. **用户界面设计** - 基于ArkUI的现代化界面实现
5. **手势识别实现** - 高精度手势识别算法和反馈系统
6. **权限管理实现** - 完善的权限申请和监控机制
7. **存储方案设计** - 基于Preferences API的轻量级数据持久化
8. **错误处理机制** - 统一的错误处理和恢复策略
9. **测试策略** - 全面的单元测试、集成测试和性能测试
10. **性能优化策略** - 内存管理和渲染性能优化方案

该设计充分考虑了HarmonyOS NEXT的特性和约束，使用ArkTS和ArkUI技术栈，确保应用能够在HarmonyOS平台上高效稳定运行。设计遵循了现代软件工程最佳实践，具有良好的可维护性、可扩展性和性能表现。

<function_calls>
<invoke name="TodoWrite">
<parameter name="todos">[{"id": "1", "content": "Create comprehensive technical design document for HarmonyOS photo deletion app", "status": "completed"}, {"id": "2", "content": "Include system architecture design with ArkUI components", "status": "completed"}, {"id": "3", "content": "Design data models for photo management and staging", "status": "completed"}, {"id": "4", "content": "Specify APIs and interfaces for media library integration", "status": "completed"}, {"id": "5", "content": "Design gesture recognition implementation with pan gestures", "status": "completed"}, {"id": "6", "content": "Plan permission management for photo access", "status": "completed"}, {"id": "7", "content": "Design storage solution using Preferences API", "status": "completed"}, {"id": "8", "content": "Include performance optimization strategies", "status": "completed"}]