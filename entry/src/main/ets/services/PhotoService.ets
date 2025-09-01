import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { dataSharePredicates } from '@kit.ArkData';
import { image } from '@kit.ImageKit';
import { common, abilityAccessCtrl } from '@kit.AbilityKit';
import { PhotoModel, PhotoStatus, createPhotoModel, PhotoData } from '../models/PhotoModel';
import { BusinessError } from '@ohos.base';
import { PhotoPickerService, PickerResult } from './PhotoPickerService';

export interface DeleteResult {
  success: boolean;
  deletedCount: number;
  failedCount: number;
  message: string;
  errors: string[];
}

export interface BatchInfo {
  currentBatch: number;
  totalBatches: number;
  totalPhotos: number;
}

export interface DeleteInfo {
  deletedCount: number;
  deletedIndices: number[];
  deletionTime: number;
  originalIndex: number; // 删除前用户所在的位置
}

/**
 * 照片管理服务
 * 负责照片的获取、缓存、删除等操作
 */
export class PhotoService {
  private static instance: PhotoService;
  private phAccessHelper: photoAccessHelper.PhotoAccessHelper | null = null;
  private context: common.UIAbilityContext | null = null;
  private photoPickerService: PhotoPickerService;
  private usePickerMode: boolean = false; // 切换到直接访问模式
  private allPhotosCache: PhotoModel[] = []; // 缓存所有照片
  private currentBatch: number = 0; // 当前批次
  private batchSize: number = 30; // 每批照片数量
  private lastDeleteInfo: DeleteInfo | null = null; // 最近一次删除操作信息
  
  private constructor() {
    this.photoPickerService = PhotoPickerService.getInstance();
  }
  
  static getInstance(): PhotoService {
    if (!PhotoService.instance) {
      PhotoService.instance = new PhotoService();
    }
    return PhotoService.instance;
  }
  
  /**
   * 初始化PhotoService
   */
  async initialize(context: common.UIAbilityContext): Promise<void> {
    try {
      this.context = context;
      
      // 初始化PhotoAccessHelper用于直接访问
      this.phAccessHelper = photoAccessHelper.getPhotoAccessHelper(context);
      
      console.info('PhotoService 初始化成功 - 直接访问模式');
      
      // 直接加载所有照片到缓存
      await this.loadAllPhotosToCache();
      
    } catch (error) {
      const err = error as BusinessError;
      console.error('PhotoService 初始化失败:', JSON.stringify(err));
      throw new Error('PhotoService 初始化失败: ' + (err.message || '未知错误'));
    }
  }

  
  /**
   * 设置工作模式
   */
  setPickerMode(enabled: boolean): void {
    this.usePickerMode = enabled;
    console.info(`PhotoService切换到${enabled ? 'PhotoPicker' : '直接访问'}模式`);
  }

  /**
   * 获取当前工作模式
   */
  isPickerModeEnabled(): boolean {
    return this.usePickerMode;
  }

  /**
   * 获取所有照片
   */
  async getAllPhotos(): Promise<PhotoModel[]> {
    console.info(`getAllPhotos: 缓存中有 ${this.allPhotosCache.length} 张照片`);
    
    // 直接返回当前批次的照片
    if (this.allPhotosCache.length > 0) {
      const batchPhotos = this.getCurrentBatchPhotos();
      console.info(`返回第 ${this.currentBatch + 1} 批照片，共 ${batchPhotos.length} 张`);
      return batchPhotos;
    } else {
      // 如果没有缓存，返回空数组，等待自动加载完成
      console.warn('getAllPhotos: 缓存为空，返回空数组');
      return [];
    }
  }

  /**
   * 加载所有照片到缓存
   */
  private async loadAllPhotosToCache(): Promise<void> {
    try {
      console.info('开始加载图库照片...');
      const allPhotos = await this.getAllPhotosDirectly();
      this.allPhotosCache = allPhotos;
      this.currentBatch = 0;
      console.info(`成功缓存了 ${allPhotos.length} 张照片，将分批处理`);
      
      if (allPhotos.length === 0) {
        console.warn('警告：图库中没有找到照片');
      }
    } catch (error) {
      const err = error as BusinessError;
      console.error('加载照片到缓存失败:', JSON.stringify(err));
      console.error('错误码:', err.code, '错误信息:', err.message);
      this.allPhotosCache = [];
      throw new Error('加载照片失败: ' + err.message); // 重新抛出错误，让上层知道加载失败
    }
  }

  /**
   * 获取当前批次的照片
   */
  getCurrentBatchPhotos(): PhotoModel[] {
    const startIndex = this.currentBatch * this.batchSize;
    const endIndex = Math.min(startIndex + this.batchSize, this.allPhotosCache.length);
    return this.allPhotosCache.slice(startIndex, endIndex);
  }

  /**
   * 加载下一批照片
   */
  async getNextBatch(): Promise<PhotoModel[]> {
    if (this.allPhotosCache.length === 0) {
      console.warn('没有缓存的照片，请先选择照片');
      return [];
    }

    const totalBatches = Math.ceil(this.allPhotosCache.length / this.batchSize);
    if (this.currentBatch + 1 >= totalBatches) {
      console.info('已经是最后一批照片了');
      return [];
    }

    this.currentBatch++;
    const nextBatch = this.getCurrentBatchPhotos();
    console.info(`加载第 ${this.currentBatch + 1} 批照片，共 ${nextBatch.length} 张`);
    return nextBatch;
  }

  /**
   * 检查是否还有更多照片
   */
  hasMorePhotos(): boolean {
    const totalBatches = Math.ceil(this.allPhotosCache.length / this.batchSize);
    return this.currentBatch + 1 < totalBatches;
  }

  /**
   * 获取分批信息
   */
  getBatchInfo(): BatchInfo {
    const totalBatches = Math.ceil(this.allPhotosCache.length / this.batchSize);
    return {
      currentBatch: this.currentBatch + 1,
      totalBatches: totalBatches,
      totalPhotos: this.allPhotosCache.length
    };
  }

  /**
   * 直接访问模式获取照片（需要权限）
   */
  private async getAllPhotosDirectly(): Promise<PhotoModel[]> {
    console.info('开始获取照片 - 直接访问模式');
    console.info('PhotoAccessHelper状态:', this.phAccessHelper ? '已初始化' : '未初始化');
    
    if (!this.phAccessHelper) {
      console.warn('PhotoService 未初始化');
      return [];
    }
    
    try {
      const predicates = new dataSharePredicates.DataSharePredicates();
      predicates.orderByDesc(photoAccessHelper.PhotoKeys.DATE_MODIFIED.toString());
      
      const fetchOptions: photoAccessHelper.FetchOptions = {
        fetchColumns: [
          photoAccessHelper.PhotoKeys.URI.toString(),
          photoAccessHelper.PhotoKeys.DISPLAY_NAME.toString(),
          photoAccessHelper.PhotoKeys.DATE_MODIFIED.toString(),
          photoAccessHelper.PhotoKeys.SIZE.toString(),
          photoAccessHelper.PhotoKeys.WIDTH.toString(),
          photoAccessHelper.PhotoKeys.HEIGHT.toString()
        ],
        predicates: predicates
      };
      
      const fetchResult = await this.phAccessHelper.getAssets(fetchOptions);
      const photos: PhotoModel[] = [];
      
      if (fetchResult.getCount() > 0) {
        const assets = await fetchResult.getAllObjects();
        
        for (const asset of assets) {
          const photoData: PhotoData = {
            uri: asset.uri,
            displayName: asset.displayName || 'unknown.jpg',
            dateModified: asset.get(photoAccessHelper.PhotoKeys.DATE_MODIFIED.toString()) as number || 0,
            size: asset.get(photoAccessHelper.PhotoKeys.SIZE.toString()) as number || 0,
            width: asset.get(photoAccessHelper.PhotoKeys.WIDTH.toString()) as number || 0,
            height: asset.get(photoAccessHelper.PhotoKeys.HEIGHT.toString()) as number || 0,
            mimeType: 'image/jpeg'
          };
          
          const photo = createPhotoModel(photoData);
          photos.push(photo);
        }
        
        await fetchResult.close();
      }
      
      console.info(`获取到 ${photos.length} 张照片`);
      return photos;
      
    } catch (error) {
      const err = error as BusinessError;
      console.error('获取照片失败:', JSON.stringify(err));
      throw new Error('获取照片失败: ' + (err.message || '未知错误'));
    }
  }

  /**
   * 使用PhotoPicker选择照片
   */
  async pickPhotos(maxCount: number = 300): Promise<PickerResult> {
    const result = await this.photoPickerService.pickPhotos(maxCount);
    
    if (result.success && result.photos.length > 0) {
      // 缓存所有选择的照片
      this.allPhotosCache = result.photos;
      this.currentBatch = 0; // 重置批次计数器
      
      console.info(`PhotoPicker选择了${result.photos.length}张照片，将分批处理`);
      
      // 返回第一批照片给界面
      const firstBatch = this.getCurrentBatchPhotos();
      return {
        success: true,
        photos: firstBatch,
        message: `选择了${result.photos.length}张照片，当前显示前${firstBatch.length}张`
      };
    }
    
    return result;
  }
  
  /**
   * 生成模拟照片数据用于测试
   */
  private generateMockPhotos(): PhotoModel[] {
    console.info('生成模拟照片数据进行界面测试');
    
    const mockPhotos: PhotoModel[] = [];
    
    // 生成15张模拟照片，包含我们创建的测试照片
    const photoNames = [
      '测试照片_红色背景_01.jpg',
      '测试照片_蓝色背景_02.jpg', 
      '测试照片_黄色背景_03.jpg',
      '测试照片_青色背景_04.jpg',
      '测试照片_紫色背景_05.jpg',
      '测试照片_橙色背景_06.jpg',
      '测试照片_灰色背景_07.jpg',
      '测试照片_靛蓝背景_08.jpg',
      '测试照片_品红背景_09.jpg',
      '测试照片_绿色背景_10.jpg',
      '样本照片_风景_11.jpg',
      '样本照片_人物_12.jpg',
      '样本照片_建筑_13.jpg',
      '样本照片_动物_14.jpg',
      '样本照片_美食_15.jpg'
    ];
    
    for (let i = 0; i < photoNames.length; i++) {
      const photoData: PhotoData = {
        uri: `mock://photo_${i + 1}.jpg`,
        displayName: photoNames[i],
        dateModified: Date.now() - (i * 2 * 60 * 60 * 1000), // 每张照片相差2小时
        size: (1.5 + Math.random() * 2) * 1024 * 1024, // 1.5MB-3.5MB随机大小
        width: 1920,
        height: 1080,
        mimeType: 'image/jpeg'
      };
      
      const photo = createPhotoModel(photoData);
      mockPhotos.push(photo);
    }
    
    console.info(`生成了 ${mockPhotos.length} 张模拟照片数据`);
    return mockPhotos;
  }
  
  /**
   * 获取照片缩略图
   */
  async getThumbnail(uri: string): Promise<image.PixelMap | null> {
    if (!this.phAccessHelper) {
      return null;
    }
    
    try {
      const predicates = new dataSharePredicates.DataSharePredicates();
      predicates.equalTo(photoAccessHelper.PhotoKeys.URI.toString(), uri);
      
      const fetchOptions: photoAccessHelper.FetchOptions = {
        fetchColumns: [photoAccessHelper.PhotoKeys.URI.toString()],
        predicates: predicates
      };
      
      const fetchResult = await this.phAccessHelper.getAssets(fetchOptions);
      
      if (fetchResult.getCount() > 0) {
        const asset = await fetchResult.getFirstObject();
        if (asset) {
          const thumbnailPixelMap = await asset.getThumbnail();
          await fetchResult.close();
          return thumbnailPixelMap;
        }
      }
      
      await fetchResult.close();
      return null;
      
    } catch (error) {
      console.error('获取缩略图失败:', JSON.stringify(error));
      return null;
    }
  }
  
  /**
   * 删除照片列表
   * 在HarmonyOS中，普通应用通常无法直接删除系统照片
   * 这里会先尝试直接删除，如果失败则提供用户手动删除的指导
   */
  async deletePhotos(uris: string[]): Promise<DeleteResult> {
    // 先尝试直接删除
    console.info('尝试直接删除照片...');
    const directResult = await this.deletePhotosDirectly(uris);
    
    if (directResult.success && directResult.deletedCount > 0) {
      // 如果直接删除成功，更新缓存
      console.info('直接删除成功，更新缓存');
      this.removeDeletedPhotosFromCache(uris, 0); // 暂时使用0作为原始索引，后续会从调用方传入
      return directResult;
    } else {
      // 如果直接删除失败，返回手动删除指导
      console.info('直接删除失败，提供手动删除指导');
      return {
        success: false,
        deletedCount: 0,
        failedCount: uris.length,
        message: `由于HarmonyOS系统安全限制，无法自动删除照片。\n\n请手动打开系统相册，找到并删除这${uris.length}张照片。\n\n提示：您可以通过照片名称或日期来快速找到它们。`,
        errors: ['需要手动删除']
      };
    }
  }

  /**
   * 从缓存中移除已删除的照片
   */
  private removeDeletedPhotosFromCache(deletedUris: string[], originalIndex: number = 0): void {
    if (this.allPhotosCache.length === 0) {
      console.warn('缓存为空，无需更新');
      return;
    }
    
    const beforeCount = this.allPhotosCache.length;
    
    // 记录删除位置信息用于索引调整
    const deletedIndices = deletedUris.map(uri => 
      this.allPhotosCache.findIndex(photo => photo.uri === uri)
    ).filter(index => index >= 0).sort((a, b) => a - b);
    
    console.info('准备删除的照片索引:', deletedIndices);
    
    // 从缓存中移除已删除的照片
    this.allPhotosCache = this.allPhotosCache.filter(photo => 
      !deletedUris.includes(photo.uri)
    );
    
    const afterCount = this.allPhotosCache.length;
    const removedCount = beforeCount - afterCount;
    
    // 存储删除信息供页面恢复使用
    this.lastDeleteInfo = {
      deletedCount: removedCount,
      deletedIndices: deletedIndices,
      deletionTime: Date.now(),
      originalIndex: originalIndex
    };
    
    console.info(`缓存更新：删除前${beforeCount}张，删除后${afterCount}张，实际移除${removedCount}张`);
    console.info('删除信息已记录:', this.lastDeleteInfo);
    
    // 如果当前批次超出了缓存范围，调整批次
    const maxBatch = Math.floor(this.allPhotosCache.length / this.batchSize);
    if (this.currentBatch > maxBatch) {
      this.currentBatch = Math.max(0, maxBatch);
      console.info(`当前批次调整为：${this.currentBatch}`);
    }
  }

  /**
   * PhotoPicker模式删除（模拟删除）
   */
  private async deletePhotosPickerMode(uris: string[]): Promise<DeleteResult> {
    console.info(`PhotoPicker模式：模拟删除 ${uris.length} 张照片`);
    
    if (uris.length === 0) {
      return {
        success: true,
        deletedCount: 0,
        failedCount: 0,
        message: '没有需要删除的照片',
        errors: []
      };
    }

    try {
      const result = await this.photoPickerService.simulateDelete(uris);
      
      return {
        success: result.success,
        deletedCount: result.success ? uris.length : 0,
        failedCount: result.success ? 0 : uris.length,
        message: result.message,
        errors: result.success ? [] : ['PhotoPicker模式无法执行真实删除']
      };
      
    } catch (error) {
      const err = error as BusinessError;
      return {
        success: false,
        deletedCount: 0,
        failedCount: uris.length,
        message: '模拟删除失败: ' + (err.message || '未知错误'),
        errors: [err.message || '未知错误']
      };
    }
  }

  /**
   * 直接访问模式删除（真实删除，需要权限）
   */
  private async deletePhotosDirectly(uris: string[]): Promise<DeleteResult> {
    console.info(`=== 开始删除 ${uris.length} 张照片 - 直接访问模式 ===`);
    console.info('待删除URI列表:', uris);
    
    if (uris.length === 0) {
      console.warn('没有照片需要删除');
      return {
        success: true,
        deletedCount: 0,
        failedCount: 0,
        message: '没有需要删除的照片',
        errors: []
      };
    }
    
    if (!this.phAccessHelper || !this.context) {
      console.error('PhotoService 未初始化 - phAccessHelper:', !!this.phAccessHelper, 'context:', !!this.context);
      return {
        success: false,
        deletedCount: 0,
        failedCount: uris.length,
        message: 'PhotoService 未初始化',
        errors: ['服务未初始化']
      };
    }
    
    console.info('PhotoService 初始化正常，开始删除流程');
    
    // 检查写权限
    try {
      const atManager = abilityAccessCtrl.createAtManager();
      const writePermissionStatus = await atManager.checkAccessToken(
        this.context.applicationInfo.accessTokenId,
        'ohos.permission.WRITE_IMAGEVIDEO'
      );
      
      console.info('WRITE_IMAGEVIDEO权限状态:', writePermissionStatus === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED ? '已授予' : '未授予');
      
      if (writePermissionStatus !== abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED) {
        return {
          success: false,
          deletedCount: 0,
          failedCount: uris.length,
          message: '缺少写权限，无法删除照片',
          errors: ['需要WRITE_IMAGEVIDEO权限才能删除照片']
        };
      }
    } catch (permError) {
      console.error('检查权限时出错:', permError);
    }

    try {
      // 获取需要删除的资产
      const assetsToDelete: photoAccessHelper.PhotoAsset[] = [];
      const errors: string[] = [];
      
      console.info('=== 第1步：获取要删除的照片资产 ===');
      for (let i = 0; i < uris.length; i++) {
        const uri = uris[i];
        console.info(`正在获取资产 ${i + 1}/${uris.length}: ${uri}`);
        
        try {
          const predicates = new dataSharePredicates.DataSharePredicates();
          predicates.equalTo(photoAccessHelper.PhotoKeys.URI.toString(), uri);
          
          const fetchOptions: photoAccessHelper.FetchOptions = {
            fetchColumns: [
              photoAccessHelper.PhotoKeys.URI.toString(),
              photoAccessHelper.PhotoKeys.DISPLAY_NAME.toString()
            ],
            predicates: predicates
          };
          
          const fetchResult = await this.phAccessHelper.getAssets(fetchOptions);
          console.info(`获取结果数量: ${fetchResult.getCount()}`);
          
          if (fetchResult.getCount() > 0) {
            const asset = await fetchResult.getFirstObject();
            if (asset) {
              console.info(`成功获取资产: ${asset.displayName || 'Unknown'} - ${asset.uri}`);
              assetsToDelete.push(asset);
            } else {
              console.warn(`资产为空: ${uri}`);
              errors.push(`资产为空: ${uri}`);
            }
          } else {
            console.warn(`未找到资产: ${uri}`);
            errors.push(`未找到资产: ${uri}`);
          }
          
          await fetchResult.close();
          
        } catch (error) {
          const err = error as BusinessError;
          console.error(`获取资产失败 ${uri}:`, 'code:', err.code, 'message:', err.message);
          errors.push(`获取资产失败: ${uri} (${err.code}: ${err.message})`);
        }
      }
      
      console.info(`=== 资产获取完成：成功${assetsToDelete.length}个，失败${errors.length}个 ===`);
      
      // 执行批量删除
      let deletedCount = 0;
      
      if (assetsToDelete.length > 0) {
        console.info(`=== 第2步：执行批量删除 ${assetsToDelete.length} 个资产 ===`);
        try {
          // 使用MediaAssetChangeRequest.deleteAssets批量删除
          console.info('调用 MediaAssetChangeRequest.deleteAssets');
          await photoAccessHelper.MediaAssetChangeRequest.deleteAssets(this.context, assetsToDelete);
          deletedCount = assetsToDelete.length;
          
          console.info(`✅ 批量删除成功: ${deletedCount} 张照片`);
          
        } catch (error) {
          const err = error as BusinessError;
          console.error('❌ 批量删除失败 - 错误码:', err.code, '错误信息:', err.message);
          console.error('完整错误对象:', JSON.stringify(err));
          
          // 如果批量删除失败，尝试逐个删除
          console.info('=== 批量删除失败，尝试逐个删除 ===');
          deletedCount = 0;
          
          for (let i = 0; i < assetsToDelete.length; i++) {
            const asset = assetsToDelete[i];
            try {
              console.info(`尝试删除第 ${i + 1} 个资产: ${asset.displayName}`);
              await photoAccessHelper.MediaAssetChangeRequest.deleteAssets(this.context, [asset]);
              deletedCount++;
              console.info(`✅ 成功删除: ${asset.displayName}`);
            } catch (singleError) {
              const singleErr = singleError as BusinessError;
              console.error(`❌ 删除失败: ${asset.displayName} - ${singleErr.code}: ${singleErr.message}`);
              errors.push(`删除失败: ${asset.displayName} (${singleErr.code}: ${singleErr.message})`);
            }
          }
          
          if (deletedCount === 0) {
            errors.push('批量删除失败: ' + (err.message || '未知错误'));
          }
        }
      } else {
        console.warn('没有有效的资产可以删除');
        errors.push('没有找到有效的照片资产');
      }
      
      const failedCount = uris.length - deletedCount;
      
      const result: DeleteResult = {
        success: deletedCount > 0 || uris.length === 0,
        deletedCount: deletedCount,
        failedCount: failedCount,
        message: `删除完成：成功 ${deletedCount} 张，失败 ${failedCount} 张`,
        errors: errors
      };
      
      console.info(`=== 删除结果 ===`);
      console.info('成功:', result.success);
      console.info('成功数量:', result.deletedCount);
      console.info('失败数量:', result.failedCount);
      console.info('错误信息:', result.errors);
      
      return result;
      
    } catch (error) {
      const err = error as BusinessError;
      console.error('=== 删除照片过程出现未捕获异常 ===');
      console.error('错误码:', err.code);
      console.error('错误信息:', err.message);
      console.error('完整错误:', JSON.stringify(err));
      
      const result: DeleteResult = {
        success: false,
        deletedCount: 0,
        failedCount: uris.length,
        message: '删除失败: ' + (err.message || '未知错误'),
        errors: [err.message || '未知错误']
      };
      
      console.error('=== 返回失败结果 ===', result);
      return result;
    }
  }
  
  /**
   * 根据URI获取单张照片信息
   */
  async getPhotoByUri(uri: string): Promise<PhotoModel | null> {
    if (!this.phAccessHelper) {
      return null;
    }
    
    try {
      const predicates = new dataSharePredicates.DataSharePredicates();
      predicates.equalTo(photoAccessHelper.PhotoKeys.URI.toString(), uri);
      
      const fetchOptions: photoAccessHelper.FetchOptions = {
        fetchColumns: [
          photoAccessHelper.PhotoKeys.URI.toString(),
          photoAccessHelper.PhotoKeys.DISPLAY_NAME.toString(),
          photoAccessHelper.PhotoKeys.DATE_MODIFIED.toString(),
          photoAccessHelper.PhotoKeys.SIZE.toString(),
          photoAccessHelper.PhotoKeys.WIDTH.toString(),
          photoAccessHelper.PhotoKeys.HEIGHT.toString()
        ],
        predicates: predicates
      };
      
      const fetchResult = await this.phAccessHelper.getAssets(fetchOptions);
      
      if (fetchResult.getCount() > 0) {
        const asset = await fetchResult.getFirstObject();
        if (asset) {
          const photoData: PhotoData = {
            uri: asset.uri,
            displayName: asset.displayName || 'unknown.jpg',
            dateModified: asset.get(photoAccessHelper.PhotoKeys.DATE_MODIFIED.toString()) as number || 0,
            size: asset.get(photoAccessHelper.PhotoKeys.SIZE.toString()) as number || 0,
            width: asset.get(photoAccessHelper.PhotoKeys.WIDTH.toString()) as number || 0,
            height: asset.get(photoAccessHelper.PhotoKeys.HEIGHT.toString()) as number || 0,
            mimeType: 'image/jpeg'
          };
          
          await fetchResult.close();
          return createPhotoModel(photoData);
        }
      }
      
      await fetchResult.close();
      return null;
      
    } catch (error) {
      console.error('获取单张照片失败:', JSON.stringify(error));
      return null;
    }
  }
  
  /**
   * 获取最近一次删除操作的信息
   */
  getLastDeleteInfo(): DeleteInfo | null {
    return this.lastDeleteInfo;
  }
  
  /**
   * 清除删除操作信息（用于标记信息已被处理）
   */
  clearLastDeleteInfo(): void {
    this.lastDeleteInfo = null;
    console.info('删除操作信息已清除');
  }
  
  /**
   * 设置删除前的用户位置信息
   */
  setOriginalIndex(index: number): void {
    if (this.lastDeleteInfo) {
      this.lastDeleteInfo.originalIndex = index;
      console.info(`更新删除前用户位置: ${index}`);
    }
  }
}