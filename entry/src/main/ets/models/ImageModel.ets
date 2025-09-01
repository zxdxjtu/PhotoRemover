/**
 * 图片优化相关数据模型
 */

export interface ImageSize {
  width: number;
  height: number;
}

export interface CacheStatistics {
  hitCount: number;
  missCount: number;
  totalRequests: number;
  hitRate: number;
}

export interface CacheInfo {
  size: number;
  maxSize: number;
}