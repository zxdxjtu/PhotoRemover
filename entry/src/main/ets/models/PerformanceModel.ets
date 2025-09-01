/**
 * 性能监控数据模型
 */

export interface PerformanceMetrics {
  photoLoadTime: number[];
  gestureResponseTime: number[];
  imageOptimizationTime: number[];
  memoryUsage: number[];
  cacheHitRate: number;
}

export interface PerformanceThresholds {
  MAX_PHOTO_LOAD_TIME: number;
  MAX_GESTURE_RESPONSE_TIME: number;
  MAX_IMAGE_OPTIMIZATION_TIME: number;
  MAX_MEMORY_USAGE: number;
  MIN_CACHE_HIT_RATE: number;
}

export interface StatisticsData {
  avg: number;
  max: number;
  min: number;
}

export interface MemoryStatistics extends StatisticsData {
  current: number;
}

export interface PerformanceStats {
  photoLoadTime: StatisticsData;
  gestureResponseTime: StatisticsData;
  imageOptimizationTime: StatisticsData;
  memoryUsage: MemoryStatistics;
  cacheHitRate: number;
  healthScore: number;
}

export interface PerformanceReport {
  timestamp: string;
  healthScore: number;
  metrics: PerformanceStats;
  issues: string[];
  recommendations: string[];
}