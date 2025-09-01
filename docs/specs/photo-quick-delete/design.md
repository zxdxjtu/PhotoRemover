# 快速照片删除应用 - 技术设计文档

## 1. 系统架构设计

### 1.1 整体架构
采用HarmonyOS NEXT原生应用架构，基于ArkTS + ArkUI技术栈，遵循MVVM（Model-View-ViewModel）设计模式。

```
┌─────────────────────────────────────┐
│              UI Layer               │
│  (ArkUI Components & Pages)         │
├─────────────────────────────────────┤
│           ViewModel Layer           │
│  (State Management & Logic)         │
├─────────────────────────────────────┤
│            Service Layer            │
│  (Business Logic Services)          │
├─────────────────────────────────────┤
│             Data Layer              │
│  (Repository & Data Source)         │
├─────────────────────────────────────┤
│            System Layer             │
│  (HarmonyOS APIs & Native Calls)    │
└─────────────────────────────────────┘
```

### 1.2 核心技术栈
- **开发语言**: ArkTS (基于TypeScript的HarmonyOS专用语言)
- **UI框架**: ArkUI (HarmonyOS原生声明式UI框架)
- **系统API**: HarmonyOS NEXT API 12+
- **权限管理**: abilityAccessCtrl
- **媒体访问**: photoAccessHelper (@kit.MediaLibraryKit)
- **手势识别**: PanGesture (ArkUI内置手势识别)
- **数据存储**: Preferences (轻量级键值对存储)
- **状态管理**: @State, @Provide/@Consume装饰器

### 1.3 模块架构

#### 核心模块
```
PhotoRemover/
├── pages/                    # 页面层
│   ├── PhotoSelectionPage   # 照片选择页面
│   └── PhotoCompletionPage  # 照片完成页面
├── viewmodels/              # 视图模型层
│   ├── PhotoSelectionVM     # 照片选择视图模型
│   └── PhotoCompletionVM    # 照片完成视图模型
├── services/                # 服务层
│   ├── PhotoService         # 照片管理服务
│   ├── PermissionService    # 权限管理服务
│   └── GestureService       # 手势识别服务
├── models/                  # 数据模型层
│   ├── PhotoModel           # 照片数据模型
│   └── AppState            # 应用状态模型
├── utils/                   # 工具类
│   ├── GestureUtils         # 手势工具类
│   └── AnimationUtils       # 动画工具类
└── common/                  # 公共组件
    ├── LoadingComponent     # 加载组件
    └── EmptyComponent       # 空状态组件
```

## 2. 数据模型设计

### 2.1 照片数据模型

```typescript
// models/PhotoModel.ets
export interface PhotoModel {
  uri: string;                    // 照片URI
  displayName: string;            // 文件名
  dateModified: number;          // 修改时间戳
  size: number;                  // 文件大小
  width: number;                 // 图片宽度
  height: number;                // 图片高度
  mimeType: string;              // MIME类型
  status: PhotoStatus;           // 照片状态
}

export enum PhotoStatus {
  UNPROCESSED = 'unprocessed',   // 未处理
  MARKED_DELETE = 'marked_delete', // 标记删除
  KEPT = 'kept',                 // 已保留
  DELETED = deleted'             // 已删除
}
```

### 2.2 应用状态模型

```typescript
// models/AppState.ets
export interface AppState {
  currentPhotoIndex: number;     // 当前照片索引
  totalPhotos: number;           // 照片总数
  processedCount: number;        // 已处理数量
  markedDeleteCount: number;     // 标记删除数量
  isLoading: boolean;            // 加载状态
  hasPermission: boolean;        // 权限状态
  errorMessage?: string;         // 错误信息
}
```

### 2.3 手势状态模型

```typescript
// models/GestureModel.ets
export interface GestureState {
  startX: number;               // 起始X坐标
  startY: number;               // 起始Y坐标
  deltaX: number;               // X轴偏移量
  deltaY: number;               // Y轴偏移量
  direction: GestureDirection;  // 手势方向
  progress: number;             // 手势进度(0-1)
  isActive: boolean;            // 手势激活状态
}

export enum GestureDirection {
  NONE = 'none',
  LEFT = 'left',
  RIGHT = 'right',
  UP = 'up',
  DOWN = 'down'
}
```

## 3. API接口设计

### 3.1 PhotoService接口

```typescript
// services/PhotoService.ets
export class PhotoService {
  
  /**
   * 获取所有照片列表
   * @returns Promise<PhotoModel[]> 照片列表
   */
  async getAllPhotos(): Promise<PhotoModel[]>
  
  /**
   * 删除指定照片
   * @param uris 照片URI列表
   * @returns Promise<boolean> 删除结果
   */
  async deletePhotos(uris: string[]): Promise<boolean>
  
  /**
   * 获取照片缩略图
   * @param uri 照片URI
   * @param size 缩略图尺寸
   * @returns Promise<PixelMap> 缩略图
   */
  async getThumbnail(uri: string, size: image.Size): Promise<image.PixelMap>
  
  /**
   * 预加载下一张照片
   * @param index 照片索引
   */
  preloadNextPhoto(index: number): void
}
```

### 3.2 PermissionService接口

```typescript
// services/PermissionService.ets
export class PermissionService {
  
  /**
   * 检查照片访问权限
   * @returns Promise<boolean> 权限状态
   */
  async checkPhotoPermission(): Promise<boolean>
  
  /**
   * 申请照片访问权限
   * @returns Promise<boolean> 申请结果
   */
  async requestPhotoPermission(): Promise<boolean>
  
  /**
   * 打开应用设置页面
   */
  openAppSettings(): void
}
```

### 3.3 GestureService接口

```typescript
// services/GestureService.ets
export class GestureService {
  
  /**
   * 识别手势方向
   * @param deltaX X轴偏移
   * @param deltaY Y轴偏移
   * @returns GestureDirection 手势方向
   */
  recognizeDirection(deltaX: number, deltaY: number): GestureDirection
  
  /**
   * 计算手势进度
   * @param delta 偏移量
   * @param threshold 阈值
   * @returns number 进度值(0-1)
   */
  calculateProgress(delta: number, threshold: number): number
  
  /**
   * 判断手势是否触发
   * @param progress 手势进度
   * @returns boolean 是否触发
   */
  shouldTrigger(progress: number): boolean
}
```

## 4. 用户界面设计

### 4.1 照片选择页面布局

```typescript
// pages/PhotoSelectionPage.ets
@Entry
@Component
struct PhotoSelectionPage {
  @State private viewModel: PhotoSelectionVM = new PhotoSelectionVM()
  
  build() {
    Column() {
      // 顶部状态栏
      Row() {
        Text(`${this.viewModel.currentIndex + 1} / ${this.viewModel.totalCount}`)
          .fontSize(14)
          .fontColor(Color.Gray)
        
        Button('完成')
          .onClick(() => this.viewModel.onCompleteClick())
      }
      .width('100%')
      .height(60)
      .padding({ left: 20, right: 20 })
      .justifyContent(FlexAlign.SpaceBetween)
      
      // 照片显示区域
      Stack() {
        if (this.viewModel.currentPhoto) {
          Image(this.viewModel.currentPhoto.uri)
            .width('100%')
            .height('100%')
            .objectFit(ImageFit.Contain)
            .gesture(
              PanGesture()
                .onActionStart((event) => this.viewModel.onGestureStart(event))
                .onActionUpdate((event) => this.viewModel.onGestureUpdate(event))
                .onActionEnd((event) => this.viewModel.onGestureEnd(event))
            )
        } else {
          LoadingComponent()
        }
        
        // 手势指示器
        if (this.viewModel.gestureProgress > 0) {
          GestureIndicator({ 
            direction: this.viewModel.gestureDirection,
            progress: this.viewModel.gestureProgress 
          })
        }
      }
      .layoutWeight(1)
      
      // 底部操作指引
      Row() {
        Column() {
          Image($r('app.media.swipe_left_icon'))
            .width(24)
            .height(24)
          Text('左滑删除')
            .fontSize(12)
            .fontColor(Color.Gray)
        }
        
        Column() {
          Image($r('app.media.swipe_up_icon'))
            .width(24)
            .height(24)
          Text('上滑保留')
            .fontSize(12)
            .fontColor(Color.Gray)
        }
      }
      .width('100%')
      .height(80)
      .justifyContent(FlexAlign.SpaceAround)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Black)
  }
}
```

### 4.2 照片完成页面布局

```typescript
// pages/PhotoCompletionPage.ets
@Entry
@Component  
struct PhotoCompletionPage {
  @State private viewModel: PhotoCompletionVM = new PhotoCompletionVM()
  
  build() {
    Column() {
      // 顶部导航栏
      Row() {
        Button('返回')
          .onClick(() => this.viewModel.goBack())
        
        Text('确认删除')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
        
        Button('确认')
          .onClick(() => this.viewModel.confirmDelete())
      }
      .width('100%')
      .height(60)
      .padding({ left: 20, right: 20 })
      .justifyContent(FlexAlign.SpaceBetween)
      
      // 统计信息
      Text(`共选择 ${this.viewModel.markedPhotos.length} 张照片删除`)
        .fontSize(14)
        .fontColor(Color.Gray)
        .margin({ top: 10, bottom: 20 })
      
      // 照片网格
      if (this.viewModel.markedPhotos.length > 0) {
        Grid() {
          ForEach(this.viewModel.markedPhotos, (photo: PhotoModel, index: number) => {
            GridItem() {
              Stack() {
                Image(photo.uri)
                  .width('100%')
                  .height('100%')
                  .objectFit(ImageFit.Cover)
                  .borderRadius(8)
                  .onClick(() => this.viewModel.toggleSelection(index))
                
                // 选中状态覆盖层
                if (this.viewModel.selectedIndices.includes(index)) {
                  Row() {
                    Image($r('app.media.check_icon'))
                      .width(24)
                      .height(24)
                      .fillColor(Color.White)
                  }
                  .width('100%')
                  .height('100%')
                  .backgroundColor('rgba(0, 0, 0, 0.5)')
                  .borderRadius(8)
                  .justifyContent(FlexAlign.Center)
                }
              }
            }
            .width('100%')
            .aspectRatio(1)
          })
        }
        .columnsTemplate('1fr 1fr 1fr')
        .rowsGap(10)
        .columnsGap(10)
        .padding({ left: 20, right: 20 })
        .layoutWeight(1)
      } else {
        EmptyComponent({ message: '没有选择要删除的照片' })
          .layoutWeight(1)
      }
      
      // 底部操作按钮
      if (this.viewModel.selectedIndices.length > 0) {
        Button(`恢复选中的 ${this.viewModel.selectedIndices.length} 张照片`)
          .width('80%')
          .height(50)
          .margin({ top: 20, bottom: 30 })
          .onClick(() => this.viewModel.restoreSelected())
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.White)
  }
}
```

## 5. 手势识别实现

### 5.1 PanGesture配置

```typescript
// utils/GestureUtils.ets
export class GestureUtils {
  // 手势阈值配置
  static readonly SWIPE_THRESHOLD_HORIZONTAL = 100  // 水平滑动阈值
  static readonly SWIPE_THRESHOLD_VERTICAL = 120    // 垂直滑动阈值
  static readonly TRIGGER_RATIO = 0.3               // 触发比例
  static readonly VELOCITY_THRESHOLD = 500          // 速度阈值
  
  /**
   * 创建照片滑动手势
   */
  static createPhotoSwipeGesture(
    onStart: (event: GestureEvent) => void,
    onUpdate: (event: GestureEvent) => void,
    onEnd: (event: GestureEvent) => void
  ): PanGestureInterface {
    return PanGesture({
      fingers: 1,                    // 单指手势
      direction: PanDirection.All,   // 全方向
      distance: 10                   // 最小识别距离
    })
    .onActionStart(onStart)
    .onActionUpdate(onUpdate) 
    .onActionEnd(onEnd)
  }
  
  /**
   * 计算手势方向
   */
  static calculateDirection(deltaX: number, deltaY: number): GestureDirection {
    const absX = Math.abs(deltaX)
    const absY = Math.abs(deltaY)
    
    // 判断主要方向
    if (absX > absY) {
      return deltaX > 0 ? GestureDirection.RIGHT : GestureDirection.LEFT
    } else {
      return deltaY > 0 ? GestureDirection.DOWN : GestureDirection.UP
    }
  }
  
  /**
   * 计算手势进度
   */
  static calculateProgress(
    delta: number, 
    threshold: number, 
    screenSize: number
  ): number {
    const progress = Math.abs(delta) / (screenSize * this.TRIGGER_RATIO)
    return Math.min(progress, 1.0)
  }
  
  /**
   * 判断是否应该触发手势
   */
  static shouldTriggerGesture(
    delta: number, 
    velocity: number, 
    screenSize: number
  ): boolean {
    const distance = Math.abs(delta)
    const triggerDistance = screenSize * this.TRIGGER_RATIO
    
    // 距离足够或速度足够快
    return distance >= triggerDistance || Math.abs(velocity) >= this.VELOCITY_THRESHOLD
  }
}
```

### 5.2 手势状态管理

```typescript
// viewmodels/PhotoSelectionVM.ets  
export class PhotoSelectionVM extends ViewModelBase {
  @State gestureState: GestureState = {
    startX: 0, startY: 0, deltaX: 0, deltaY: 0,
    direction: GestureDirection.NONE, progress: 0, isActive: false
  }
  
  /**
   * 手势开始处理
   */
  onGestureStart(event: GestureEvent): void {
    this.gestureState = {
      startX: event.fingerList[0].globalX,
      startY: event.fingerList[0].globalY,
      deltaX: 0, deltaY: 0,
      direction: GestureDirection.NONE,
      progress: 0, isActive: true
    }
  }
  
  /**
   * 手势更新处理
   */
  onGestureUpdate(event: GestureEvent): void {
    if (!this.gestureState.isActive) return
    
    const currentX = event.fingerList[0].globalX
    const currentY = event.fingerList[0].globalY
    
    this.gestureState.deltaX = currentX - this.gestureState.startX
    this.gestureState.deltaY = currentY - this.gestureState.startY
    
    // 计算方向和进度
    this.gestureState.direction = GestureUtils.calculateDirection(
      this.gestureState.deltaX, 
      this.gestureState.deltaY
    )
    
    const screenWidth = display.getDefaultDisplaySync().width
    const screenHeight = display.getDefaultDisplaySync().height
    
    if (this.gestureState.direction === GestureDirection.LEFT || 
        this.gestureState.direction === GestureDirection.RIGHT) {
      this.gestureState.progress = GestureUtils.calculateProgress(
        this.gestureState.deltaX, 
        GestureUtils.SWIPE_THRESHOLD_HORIZONTAL, 
        screenWidth
      )
    } else {
      this.gestureState.progress = GestureUtils.calculateProgress(
        this.gestureState.deltaY,
        GestureUtils.SWIPE_THRESHOLD_VERTICAL,
        screenHeight  
      )
    }
    
    // 触发UI更新
    this.notifyPropertyChanged('gestureState')
  }
  
  /**
   * 手势结束处理
   */
  onGestureEnd(event: GestureEvent): void {
    if (!this.gestureState.isActive) return
    
    const screenWidth = display.getDefaultDisplaySync().width
    const screenHeight = display.getDefaultDisplaySync().height
    const velocityX = event.velocityX
    const velocityY = event.velocityY
    
    let shouldTrigger = false
    
    // 判断是否触发操作
    if (this.gestureState.direction === GestureDirection.LEFT) {
      shouldTrigger = GestureUtils.shouldTriggerGesture(
        this.gestureState.deltaX, velocityX, screenWidth
      )
      if (shouldTrigger) {
        this.markCurrentPhotoForDelete()
      }
    } else if (this.gestureState.direction === GestureDirection.UP) {
      shouldTrigger = GestureUtils.shouldTriggerGesture(
        this.gestureState.deltaY, velocityY, screenHeight
      )
      if (shouldTrigger) {
        this.keepCurrentPhoto()
      }
    }
    
    // 重置手势状态
    this.gestureState = {
      startX: 0, startY: 0, deltaX: 0, deltaY: 0,
      direction: GestureDirection.NONE, progress: 0, isActive: false
    }
    
    // 如果没有触发，播放回弹动画
    if (!shouldTrigger) {
      this.playBounceBackAnimation()
    }
  }
}
```

## 6. 权限管理实现

### 6.1 权限配置

```json5
// entry/src/main/module.json5
{
  "module": {
    "requestPermissions": [
      {
        "name": "ohos.permission.READ_MEDIA",
        "reason": "$string:permission_read_media_reason",
        "usedScene": {
          "abilities": ["EntryAbility"],
          "when": "inuse"
        }
      },
      {
        "name": "ohos.permission.WRITE_MEDIA", 
        "reason": "$string:permission_write_media_reason",
        "usedScene": {
          "abilities": ["EntryAbility"],
          "when": "inuse"
        }
      }
    ]
  }
}
```

### 6.2 权限管理服务

```typescript
// services/PermissionService.ets
import { abilityAccessCtrl, common, Permissions } from '@kit.AbilityKit'
import { BusinessError } from '@kit.BasicServicesKit'

export class PermissionService {
  private static instance: PermissionService
  private atManager: abilityAccessCtrl.AtManager
  private context: common.UIAbilityContext
  
  private constructor() {
    this.atManager = abilityAccessCtrl.createAtManager()
  }
  
  static getInstance(): PermissionService {
    if (!PermissionService.instance) {
      PermissionService.instance = new PermissionService()
    }
    return PermissionService.instance
  }
  
  setContext(context: common.UIAbilityContext): void {
    this.context = context
  }
  
  /**
   * 检查照片权限状态
   */
  async checkPhotoPermissions(): Promise<boolean> {
    try {
      const readResult = await this.atManager.checkAccessToken(
        this.context.applicationInfo.accessTokenId,
        'ohos.permission.READ_MEDIA'
      )
      const writeResult = await this.atManager.checkAccessToken(
        this.context.applicationInfo.accessTokenId, 
        'ohos.permission.WRITE_MEDIA'
      )
      
      return readResult === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED &&
             writeResult === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED
    } catch (error) {
      console.error('Error checking permissions:', JSON.stringify(error))
      return false
    }
  }
  
  /**
   * 申请照片权限
   */
  async requestPhotoPermissions(): Promise<boolean> {
    const permissions: Permissions[] = [
      'ohos.permission.READ_MEDIA',
      'ohos.permission.WRITE_MEDIA'
    ]
    
    try {
      const result = await this.atManager.requestPermissionsFromUser(
        this.context, 
        permissions
      )
      
      // 检查所有权限是否都被授予
      return result.authResults.every(authResult => 
        authResult === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED
      )
    } catch (error) {
      console.error('Error requesting permissions:', JSON.stringify(error))
      return false
    }
  }
  
  /**
   * 打开应用设置页面
   */
  async openAppSettings(): Promise<void> {
    try {
      await this.atManager.requestPermissionOnSetting(this.context)
    } catch (error) {
      console.error('Error opening app settings:', JSON.stringify(error))
    }
  }
}
```

## 7. 照片访问实现

### 7.1 PhotoService核心实现

```typescript
// services/PhotoService.ets
import { photoAccessHelper } from '@kit.MediaLibraryKit'
import { image } from '@kit.ImageKit'
import { dataSharePredicates } from '@kit.ArkData'

export class PhotoService {
  private static instance: PhotoService
  private phAccessHelper: photoAccessHelper.PhotoAccessHelper
  private context: common.UIAbilityContext
  
  private constructor() {}
  
  static getInstance(): PhotoService {
    if (!PhotoService.instance) {
      PhotoService.instance = new PhotoService()
    }
    return PhotoService.instance
  }
  
  async initialize(context: common.UIAbilityContext): Promise<void> {
    this.context = context
    this.phAccessHelper = photoAccessHelper.getPhotoAccessHelper(context)
  }
  
  /**
   * 获取所有照片，按时间倒序
   */
  async getAllPhotos(): Promise<PhotoModel[]> {
    try {
      const predicates = new dataSharePredicates.DataSharePredicates()
      predicates.orderByDesc(photoAccessHelper.PhotoKeys.DATE_MODIFIED)
      
      const fetchOptions: photoAccessHelper.FetchOptions = {
        fetchColumns: [
          photoAccessHelper.PhotoKeys.URI,
          photoAccessHelper.PhotoKeys.DISPLAY_NAME,
          photoAccessHelper.PhotoKeys.DATE_MODIFIED,
          photoAccessHelper.PhotoKeys.SIZE,
          photoAccessHelper.PhotoKeys.WIDTH,
          photoAccessHelper.PhotoKeys.HEIGHT,
          photoAccessHelper.PhotoKeys.MIME_TYPE
        ],
        predicates: predicates
      }
      
      const fetchResult = await this.phAccessHelper.getAssets(fetchOptions)
      const photos: PhotoModel[] = []
      
      for (let i = 0; i < fetchResult.getCount(); i++) {
        const asset = await fetchResult.getObjectByPosition(i)
        photos.push({
          uri: asset.uri,
          displayName: asset.displayName,
          dateModified: asset.dateModified,
          size: asset.size,
          width: asset.width,
          height: asset.height,
          mimeType: asset.mimeType,
          status: PhotoStatus.UNPROCESSED
        })
      }
      
      fetchResult.close()
      return photos
    } catch (error) {
      console.error('Error fetching photos:', JSON.stringify(error))
      return []
    }
  }
  
  /**
   * 删除指定照片
   */
  async deletePhotos(uris: string[]): Promise<boolean> {
    try {
      await this.phAccessHelper.deleteAssets(uris)
      return true
    } catch (error) {
      console.error('Error deleting photos:', JSON.stringify(error))
      return false
    }
  }
  
  /**
   * 获取照片缩略图
   */
  async getThumbnail(uri: string, size: image.Size): Promise<image.PixelMap | null> {
    try {
      const predicates = new dataSharePredicates.DataSharePredicates()
      predicates.equalTo(photoAccessHelper.PhotoKeys.URI, uri)
      
      const fetchOptions: photoAccessHelper.FetchOptions = {
        fetchColumns: [],
        predicates: predicates
      }
      
      const fetchResult = await this.phAccessHelper.getAssets(fetchOptions)
      if (fetchResult.getCount() > 0) {
        const asset = await fetchResult.getObjectByPosition(0)
        const pixelMap = await asset.getThumbnail(size)
        fetchResult.close()
        return pixelMap
      }
      
      fetchResult.close()
      return null
    } catch (error) {
      console.error('Error getting thumbnail:', JSON.stringify(error))
      return null
    }
  }
}
```

## 8. 存储方案设计

### 8.1 应用状态持久化

```typescript
// services/StorageService.ets
import { preferences } from '@kit.ArkData'

export class StorageService {
  private static instance: StorageService
  private dataPreferences: preferences.Preferences | null = null
  
  private constructor() {}
  
  static getInstance(): StorageService {
    if (!StorageService.instance) {
      StorageService.instance = new StorageService()
    }
    return StorageService.instance
  }
  
  async initialize(context: common.UIAbilityContext): Promise<void> {
    try {
      this.dataPreferences = await preferences.getPreferences(context, 'photo_remover_prefs')
    } catch (error) {
      console.error('Error initializing storage:', JSON.stringify(error))
    }
  }
  
  /**
   * 保存用户偏好设置
   */
  async saveUserPreferences(prefs: UserPreferences): Promise<void> {
    if (!this.dataPreferences) return
    
    try {
      await this.dataPreferences.put('user_preferences', JSON.stringify(prefs))
      await this.dataPreferences.flush()
    } catch (error) {
      console.error('Error saving preferences:', JSON.stringify(error))
    }
  }
  
  /**
   * 获取用户偏好设置
   */
  async getUserPreferences(): Promise<UserPreferences> {
    if (!this.dataPreferences) {
      return this.getDefaultPreferences()
    }
    
    try {
      const prefsStr = await this.dataPreferences.get('user_preferences', '')
      if (prefsStr) {
        return JSON.parse(prefsStr as string)
      }
    } catch (error) {
      console.error('Error getting preferences:', JSON.stringify(error))
    }
    
    return this.getDefaultPreferences()
  }
  
  private getDefaultPreferences(): UserPreferences {
    return {
      theme: 'system',
      gestureThreshold: 0.3,
      enableHaptic: true,
      enableAnimation: true
    }
  }
}

export interface UserPreferences {
  theme: 'light' | 'dark' | 'system'
  gestureThreshold: number
  enableHaptic: boolean
  enableAnimation: boolean
}
```

## 9. 性能优化策略

### 9.1 图片加载优化

```typescript
// utils/ImageOptimizer.ets
import { image } from '@kit.ImageKit'

export class ImageOptimizer {
  private static readonly CACHE_SIZE = 5
  private static readonly THUMBNAIL_SIZE = { width: 200, height: 200 }
  private static readonly PREVIEW_SIZE = { width: 800, height: 800 }
  
  private imageCache = new Map<string, image.PixelMap>()
  
  /**
   * 获取优化后的图片
   */
  async getOptimizedImage(uri: string, targetSize: image.Size): Promise<image.PixelMap | null> {
    const cacheKey = `${uri}_${targetSize.width}_${targetSize.height}`
    
    // 检查缓存
    if (this.imageCache.has(cacheKey)) {
      return this.imageCache.get(cacheKey)!
    }
    
    try {
      // 创建图片源
      const imageSource = image.createImageSource(uri)
      
      // 获取图片信息
      const imageInfo = await imageSource.getImageInfo()
      
      // 计算缩放比例
      const scale = Math.min(
        targetSize.width / imageInfo.size.width,
        targetSize.height / imageInfo.size.height
      )
      
      // 创建解码选项
      const decodingOptions: image.DecodingOptions = {
        sampleSize: Math.max(1, Math.floor(1 / scale)),
        rotateDegrees: 0,
        editable: false,
        desiredSize: targetSize,
        desiredRegion: { size: imageInfo.size, x: 0, y: 0 },
        desiredPixelFormat: image.PixelMapFormat.RGB_565
      }
      
      // 解码图片
      const pixelMap = await imageSource.createPixelMap(decodingOptions)
      
      // 添加到缓存
      this.addToCache(cacheKey, pixelMap)
      
      return pixelMap
    } catch (error) {
      console.error('Error optimizing image:', JSON.stringify(error))
      return null
    }
  }
  
  /**
   * 预加载下一张图片
   */
  async preloadImage(uri: string): Promise<void> {
    // 在后台线程预加载
    taskpool.execute(() => {
      this.getOptimizedImage(uri, ImageOptimizer.PREVIEW_SIZE)
    })
  }
  
  /**
   * 添加到缓存
   */
  private addToCache(key: string, pixelMap: image.PixelMap): void {
    // 如果缓存已满，删除最旧的项
    if (this.imageCache.size >= ImageOptimizer.CACHE_SIZE) {
      const firstKey = this.imageCache.keys().next().value
      const oldPixelMap = this.imageCache.get(firstKey)
      oldPixelMap?.release()
      this.imageCache.delete(firstKey)
    }
    
    this.imageCache.set(key, pixelMap)
  }
  
  /**
   * 清空缓存
   */
  clearCache(): void {
    this.imageCache.forEach((pixelMap) => {
      pixelMap.release()
    })
    this.imageCache.clear()
  }
}
```

### 9.2 手势性能优化

```typescript
// utils/AnimationUtils.ets
export class AnimationUtils {
  /**
   * 创建弹性动画曲线
   */
  static createSpringCurve(): ICurve {
    return curves.springCurve(1.0, 100, 15)
  }
  
  /**
   * 创建滑出动画
   */
  static createSlideOutAnimation(
    direction: GestureDirection, 
    duration: number = 300
  ): AnimationOptions {
    const curve = curves.cubicBezier(0.25, 0.46, 0.45, 0.94)
    
    return {
      duration: duration,
      curve: curve,
      iterations: 1,
      playMode: PlayMode.Normal
    }
  }
  
  /**
   * 执行照片切换动画
   */
  static animatePhotoTransition(
    component: any,
    direction: GestureDirection,
    onComplete: () => void
  ): void {
    const screenWidth = display.getDefaultDisplaySync().width
    const screenHeight = display.getDefaultDisplaySync().height
    
    let translateX = 0
    let translateY = 0
    
    switch (direction) {
      case GestureDirection.LEFT:
        translateX = -screenWidth
        break
      case GestureDirection.RIGHT:
        translateX = screenWidth
        break
      case GestureDirection.UP:
        translateY = -screenHeight
        break
      case GestureDirection.DOWN:
        translateY = screenHeight
        break
    }
    
    animateTo(
      this.createSlideOutAnimation(direction),
      () => {
        component.translateX = translateX
        component.translateY = translateY
        component.opacity = 0
      }
    )
    
    // 动画完成后重置并调用回调
    setTimeout(() => {
      component.translateX = 0
      component.translateY = 0
      component.opacity = 1
      onComplete()
    }, 300)
  }
}
```

## 10. 测试策略

### 10.1 单元测试结构

```typescript
// test/services/PhotoService.test.ets
import { describe, beforeAll, beforeEach, afterEach, it, expect } from '@ohos/hypium'
import { PhotoService } from '../../services/PhotoService'

export default function PhotoServiceTest() {
  describe('PhotoService', () => {
    let photoService: PhotoService
    
    beforeAll(() => {
      photoService = PhotoService.getInstance()
    })
    
    it('should get all photos in descending order', async () => {
      const photos = await photoService.getAllPhotos()
      expect(photos).not.toBe(null)
      
      if (photos.length > 1) {
        expect(photos[0].dateModified).toBeGreaterThanOrEqual(photos[1].dateModified)
      }
    })
    
    it('should handle empty photo library', async () => {
      // Mock empty result
      const photos = await photoService.getAllPhotos()
      expect(photos).toEqual([])
    })
    
    it('should delete photos successfully', async () => {
      const testUris = ['test_uri_1', 'test_uri_2']
      const result = await photoService.deletePhotos(testUris)
      expect(result).toBe(true)
    })
  })
}
```

### 10.2 集成测试

```typescript
// test/integration/PhotoSelection.test.ets
import { describe, beforeAll, beforeEach, afterEach, it, expect } from '@ohos/hypium'

export default function PhotoSelectionIntegrationTest() {
  describe('PhotoSelection Integration', () => {
    it('should complete full photo selection workflow', async () => {
      // 1. 检查权限
      const hasPermission = await PermissionService.getInstance().checkPhotoPermissions()
      expect(hasPermission).toBe(true)
      
      // 2. 加载照片
      const photos = await PhotoService.getInstance().getAllPhotos()
      expect(photos.length).toBeGreaterThan(0)
      
      // 3. 模拟手势操作
      const viewModel = new PhotoSelectionVM()
      await viewModel.initialize()
      
      // 模拟左滑删除
      viewModel.onGestureStart({ fingerList: [{ globalX: 100, globalY: 100 }] })
      viewModel.onGestureUpdate({ fingerList: [{ globalX: 50, globalY: 100 }] })
      viewModel.onGestureEnd({ fingerList: [{ globalX: 20, globalY: 100 }], velocityX: -1000 })
      
      expect(viewModel.markedDeletePhotos.length).toBe(1)
    })
  })
}
```

---

**文档版本**: v1.0  
**创建时间**: 2024-08-28  
**最后更新**: 2024-08-28