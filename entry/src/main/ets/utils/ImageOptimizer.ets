import { image } from '@kit.ImageKit';
import { taskpool } from '@kit.ArkTS';
import { ImageSize, CacheStatistics, CacheInfo } from '../models/ImageModel';

/**
 * 图片优化工具类
 * 负责图片压缩、缓存和预加载
 */
export class ImageOptimizer {
  private static readonly CACHE_SIZE = 10;
  private static readonly THUMBNAIL_SIZE: ImageSize = { width: 200, height: 200 };
  private static readonly PREVIEW_SIZE: ImageSize = { width: 800, height: 800 };
  
  private static instance: ImageOptimizer;
  private imageCache = new Map<string, image.PixelMap>();
  private cacheStats: CacheStatistics = {
    hitCount: 0,
    missCount: 0,
    totalRequests: 0,
    hitRate: 0
  };
  
  private constructor() {}
  
  static getInstance(): ImageOptimizer {
    if (!ImageOptimizer.instance) {
      ImageOptimizer.instance = new ImageOptimizer();
    }
    return ImageOptimizer.instance;
  }
  
  /**
   * 获取优化后的图片
   */
  async getOptimizedImage(uri: string, targetSize: ImageSize): Promise<image.PixelMap | null> {
    const cacheKey = `${uri}_${targetSize.width}_${targetSize.height}`;
    this.cacheStats.totalRequests++;
    
    // 检查缓存
    if (this.imageCache.has(cacheKey)) {
      console.info(`从缓存获取图片: ${cacheKey}`);
      this.cacheStats.hitCount++;
      return this.imageCache.get(cacheKey) as image.PixelMap;
    }
    
    this.cacheStats.missCount++;
    
    try {
      // 创建图片源
      const imageSource = image.createImageSource(uri);
      
      // 获取图片信息
      const imageInfo = await imageSource.getImageInfo();
      
      // 计算缩放比例
      const scale = Math.min(
        targetSize.width / imageInfo.size.width,
        targetSize.height / imageInfo.size.height
      );
      
      // 创建解码选项
      const decodingOptions: image.DecodingOptions = {
        sampleSize: Math.max(1, Math.floor(1 / scale)),
        editable: false,
        desiredSize: targetSize,
        desiredRegion: { 
          size: imageInfo.size, 
          x: 0, 
          y: 0 
        },
        desiredPixelFormat: image.PixelMapFormat.RGB_565
      };
      
      // 解码图片
      const pixelMap = await imageSource.createPixelMap(decodingOptions);
      
      // 添加到缓存
      this.addToCache(cacheKey, pixelMap);
      
      console.info(`成功优化图片: ${uri}, 原始尺寸: ${imageInfo.size.width}x${imageInfo.size.height}, 优化尺寸: ${targetSize.width}x${targetSize.height}`);
      
      return pixelMap;
    } catch (error) {
      console.error('图片优化失败:', JSON.stringify(error));
      return null;
    }
  }
  
  /**
   * 获取预览大小的图片
   */
  async getPreviewImage(uri: string): Promise<image.PixelMap | null> {
    return await this.getOptimizedImage(uri, ImageOptimizer.PREVIEW_SIZE);
  }
  
  /**
   * 获取缩略图
   */
  async getThumbnailImage(uri: string): Promise<image.PixelMap | null> {
    return await this.getOptimizedImage(uri, ImageOptimizer.THUMBNAIL_SIZE);
  }
  
  /**
   * 预加载下一张图片
   */
  async preloadImage(uri: string): Promise<void> {
    try {
      // 在后台任务中预加载
      const task = new taskpool.Task(this.loadImageInBackground, uri, ImageOptimizer.PREVIEW_SIZE);
      await taskpool.execute(task);
    } catch (error) {
      console.warn('预加载图片失败:', JSON.stringify(error));
    }
  }
  
  /**
   * 后台加载图片的任务函数
   */
  private async loadImageInBackground(uri: string, targetSize: ImageSize): Promise<void> {
    try {
      await this.getOptimizedImage(uri, targetSize);
    } catch (error) {
      console.warn('后台加载图片失败:', JSON.stringify(error));
    }
  }
  
  /**
   * 添加到缓存
   */
  private addToCache(key: string, pixelMap: image.PixelMap): void {
    // 如果缓存已满，删除最旧的项
    if (this.imageCache.size >= ImageOptimizer.CACHE_SIZE) {
      const firstKey = this.getFirstMapKey();
      const oldPixelMap = this.imageCache.get(firstKey);
      
      if (oldPixelMap) {
        try {
          oldPixelMap.release();
        } catch (error) {
          console.warn('释放旧图片内存失败:', JSON.stringify(error));
        }
      }
      
      this.imageCache.delete(firstKey);
    }
    
    this.imageCache.set(key, pixelMap);
  }
  
  /**
   * 获取Map的第一个键
   */
  private getFirstMapKey(): string {
    for (const key of this.imageCache.keys()) {
      return key;
    }
    return '';
  }
  
  /**
   * 清空缓存
   */
  clearCache(): void {
    for (const pixelMap of this.imageCache.values()) {
      try {
        pixelMap.release();
      } catch (error) {
        console.warn('释放图片内存失败:', JSON.stringify(error));
      }
    }
    
    this.imageCache.clear();
    console.info('图片缓存已清空');
  }
  
  /**
   * 检查是否已缓存
   */
  isCached(uri: string): boolean {
    const previewKey = `${uri}_${ImageOptimizer.PREVIEW_SIZE.width}_${ImageOptimizer.PREVIEW_SIZE.height}`;
    return this.imageCache.has(previewKey);
  }
  
  /**
   * 获取缓存大小
   */
  getCacheSize(): number {
    return this.imageCache.size;
  }
  
  /**
   * 获取最大缓存大小
   */
  getMaxCacheSize(): number {
    return ImageOptimizer.CACHE_SIZE;
  }
  
  /**
   * 获取缓存统计信息
   */
  getCacheStats(): CacheStatistics {
    const hitRate = this.cacheStats.totalRequests > 0 
      ? this.cacheStats.hitCount / this.cacheStats.totalRequests 
      : 0;
    
    const result: CacheStatistics = {
      hitCount: this.cacheStats.hitCount,
      missCount: this.cacheStats.missCount,
      totalRequests: this.cacheStats.totalRequests,
      hitRate: hitRate
    };
    
    return result;
  }
  
  /**
   * 优化内存使用
   */
  optimizeMemoryUsage(): void {
    if (this.imageCache.size > ImageOptimizer.CACHE_SIZE * 0.8) {
      console.info('开始优化内存使用，清理部分缓存');
      
      // 清理超出80%缓存大小的项目
      const keysToRemove: string[] = [];
      let count = 0;
      const maxRemove = Math.floor(ImageOptimizer.CACHE_SIZE * 0.3);
      
      for (const key of this.imageCache.keys()) {
        if (count >= maxRemove) break;
        keysToRemove.push(key);
        count++;
      }
      
      for (const key of keysToRemove) {
        const pixelMap = this.imageCache.get(key);
        if (pixelMap) {
          try {
            pixelMap.release();
          } catch (error) {
            console.warn('释放图片内存失败:', error);
          }
        }
        this.imageCache.delete(key);
      }
      
      console.info(`清理了 ${keysToRemove.length} 个缓存项`);
    }
  }
  
  /**
   * 计算最优尺寸
   */
  calculateOptimalSize(originalWidth: number, originalHeight: number, maxWidth: number, maxHeight: number): ImageSize {
    const widthRatio = maxWidth / originalWidth;
    const heightRatio = maxHeight / originalHeight;
    const scale = Math.min(widthRatio, heightRatio);
    
    return {
      width: Math.floor(originalWidth * scale),
      height: Math.floor(originalHeight * scale)
    };
  }
  
  /**
   * 获取缓存状态信息（保持向后兼容）
   */
  getCacheInfo(): CacheInfo {
    return {
      size: this.imageCache.size,
      maxSize: ImageOptimizer.CACHE_SIZE
    };
  }
}