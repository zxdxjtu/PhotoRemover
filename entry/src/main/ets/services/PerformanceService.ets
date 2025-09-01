import { 
  PerformanceMetrics, 
  PerformanceThresholds, 
  StatisticsData, 
  MemoryStatistics, 
  PerformanceStats,
  PerformanceReport
} from '../models/PerformanceModel';

/**
 * 性能监控服务
 * 负责监控应用性能，包括内存使用、操作耗时等
 */
export class PerformanceService {
  private static instance: PerformanceService;
  
  // 性能指标
  private metrics: PerformanceMetrics = {
    photoLoadTime: [],
    gestureResponseTime: [],
    imageOptimizationTime: [],
    memoryUsage: [],
    cacheHitRate: 0
  };
  
  // 性能阈值
  private readonly THRESHOLDS: PerformanceThresholds = {
    MAX_PHOTO_LOAD_TIME: 2000,
    MAX_GESTURE_RESPONSE_TIME: 100,
    MAX_IMAGE_OPTIMIZATION_TIME: 1000,
    MAX_MEMORY_USAGE: 100 * 1024 * 1024,
    MIN_CACHE_HIT_RATE: 0.7
  };
  
  private constructor() {}
  
  static getInstance(): PerformanceService {
    if (!PerformanceService.instance) {
      PerformanceService.instance = new PerformanceService();
    }
    return PerformanceService.instance;
  }
  
  /**
   * 记录照片加载时间
   */
  recordPhotoLoadTime(duration: number): void {
    this.metrics.photoLoadTime.push(duration);
    
    if (this.metrics.photoLoadTime.length > 100) {
      this.metrics.photoLoadTime.shift();
    }
    
    if (duration > this.THRESHOLDS.MAX_PHOTO_LOAD_TIME) {
      console.warn(`照片加载时间超过阈值: ${duration}ms > ${this.THRESHOLDS.MAX_PHOTO_LOAD_TIME}ms`);
    }
  }
  
  /**
   * 记录手势响应时间
   */
  recordGestureResponseTime(duration: number): void {
    this.metrics.gestureResponseTime.push(duration);
    
    if (this.metrics.gestureResponseTime.length > 100) {
      this.metrics.gestureResponseTime.shift();
    }
    
    if (duration > this.THRESHOLDS.MAX_GESTURE_RESPONSE_TIME) {
      console.warn(`手势响应时间超过阈值: ${duration}ms > ${this.THRESHOLDS.MAX_GESTURE_RESPONSE_TIME}ms`);
    }
  }
  
  /**
   * 记录图片优化时间
   */
  recordImageOptimizationTime(duration: number): void {
    this.metrics.imageOptimizationTime.push(duration);
    
    if (this.metrics.imageOptimizationTime.length > 100) {
      this.metrics.imageOptimizationTime.shift();
    }
    
    if (duration > this.THRESHOLDS.MAX_IMAGE_OPTIMIZATION_TIME) {
      console.warn(`图片优化时间超过阈值: ${duration}ms > ${this.THRESHOLDS.MAX_IMAGE_OPTIMIZATION_TIME}ms`);
    }
  }
  
  /**
   * 记录内存使用情况
   */
  recordMemoryUsage(usage: number): void {
    this.metrics.memoryUsage.push(usage);
    
    if (this.metrics.memoryUsage.length > 50) {
      this.metrics.memoryUsage.shift();
    }
    
    if (usage > this.THRESHOLDS.MAX_MEMORY_USAGE) {
      console.warn(`内存使用超过阈值: ${(usage / 1024 / 1024).toFixed(1)}MB > ${(this.THRESHOLDS.MAX_MEMORY_USAGE / 1024 / 1024).toFixed(1)}MB阈值`);
    }
  }
  
  /**
   * 更新缓存命中率
   */
  updateCacheHitRate(hitRate: number): void {
    this.metrics.cacheHitRate = hitRate;
    
    if (hitRate < this.THRESHOLDS.MIN_CACHE_HIT_RATE) {
      console.warn(`缓存命中率低于阈值: ${(hitRate * 100).toFixed(1)}% < ${(this.THRESHOLDS.MIN_CACHE_HIT_RATE * 100).toFixed(1)}%`);
    }
  }
  
  /**
   * 获取性能统计信息
   */
  getPerformanceStats(): PerformanceStats {
    const photoLoadStats = this.calculateStats(this.metrics.photoLoadTime);
    const gestureStats = this.calculateStats(this.metrics.gestureResponseTime);
    const optimizationStats = this.calculateStats(this.metrics.imageOptimizationTime);
    const memoryStats = this.calculateStats(this.metrics.memoryUsage);
    
    const memoryStatistics: MemoryStatistics = {
      avg: memoryStats.avg,
      max: memoryStats.max,
      min: memoryStats.min,
      current: this.metrics.memoryUsage[this.metrics.memoryUsage.length - 1] || 0
    };
    
    return {
      photoLoadTime: photoLoadStats,
      gestureResponseTime: gestureStats,
      imageOptimizationTime: optimizationStats,
      memoryUsage: memoryStatistics,
      cacheHitRate: this.metrics.cacheHitRate,
      healthScore: this.calculateHealthScore()
    };
  }
  
  /**
   * 计算统计信息
   */
  private calculateStats(data: number[]): StatisticsData {
    if (data.length === 0) {
      return { avg: 0, max: 0, min: 0 };
    }
    
    let sum = 0;
    let max = data[0];
    let min = data[0];
    
    for (const value of data) {
      sum += value;
      if (value > max) max = value;
      if (value < min) min = value;
    }
    
    const avg = sum / data.length;
    
    return { avg, max, min };
  }
  
  /**
   * 计算健康评分 (0-100)
   */
  private calculateHealthScore(): number {
    let score = 100;
    
    // 照片加载时间评分 (25分)
    const avgPhotoLoadTime = this.calculateStats(this.metrics.photoLoadTime).avg;
    if (avgPhotoLoadTime > 0) {
      const photoLoadScore = Math.max(0, 25 - (avgPhotoLoadTime / this.THRESHOLDS.MAX_PHOTO_LOAD_TIME) * 25);
      score = score - 25 + photoLoadScore;
    }
    
    // 手势响应时间评分 (25分)
    const avgGestureTime = this.calculateStats(this.metrics.gestureResponseTime).avg;
    if (avgGestureTime > 0) {
      const gestureScore = Math.max(0, 25 - (avgGestureTime / this.THRESHOLDS.MAX_GESTURE_RESPONSE_TIME) * 25);
      score = score - 25 + gestureScore;
    }
    
    // 内存使用评分 (25分)
    const currentMemory = this.metrics.memoryUsage[this.metrics.memoryUsage.length - 1] || 0;
    if (currentMemory > 0) {
      const memoryScore = Math.max(0, 25 - (currentMemory / this.THRESHOLDS.MAX_MEMORY_USAGE) * 25);
      score = score - 25 + memoryScore;
    }
    
    // 缓存命中率评分 (25分)
    const cacheScore = this.metrics.cacheHitRate * 25;
    score = score - 25 + cacheScore;
    
    return Math.max(0, Math.min(100, score));
  }
  
  /**
   * 检查性能问题
   */
  checkPerformanceIssues(): string[] {
    const issues: string[] = [];
    const stats = this.getPerformanceStats();
    
    if (stats.photoLoadTime.avg > this.THRESHOLDS.MAX_PHOTO_LOAD_TIME) {
      issues.push(`照片加载时间平均${stats.photoLoadTime.avg.toFixed(0)}ms，超过${this.THRESHOLDS.MAX_PHOTO_LOAD_TIME}ms阈值`);
    }
    
    if (stats.gestureResponseTime.avg > this.THRESHOLDS.MAX_GESTURE_RESPONSE_TIME) {
      issues.push(`手势响应时间平均${stats.gestureResponseTime.avg.toFixed(0)}ms，超过${this.THRESHOLDS.MAX_GESTURE_RESPONSE_TIME}ms阈值`);
    }
    
    if (stats.memoryUsage.current > this.THRESHOLDS.MAX_MEMORY_USAGE) {
      issues.push(`当前内存使用${(stats.memoryUsage.current / 1024 / 1024).toFixed(1)}MB，超过${(this.THRESHOLDS.MAX_MEMORY_USAGE / 1024 / 1024).toFixed(1)}MB阈值`);
    }
    
    if (stats.cacheHitRate < this.THRESHOLDS.MIN_CACHE_HIT_RATE) {
      issues.push(`缓存命中率${(stats.cacheHitRate * 100).toFixed(1)}%，低于${(this.THRESHOLDS.MIN_CACHE_HIT_RATE * 100).toFixed(1)}%阈值`);
    }
    
    return issues;
  }
  
  /**
   * 获取性能建议
   */
  getPerformanceRecommendations(): string[] {
    const recommendations: string[] = [];
    const issues = this.checkPerformanceIssues();
    
    if (issues.length === 0) {
      recommendations.push('应用性能良好，无需优化');
      return recommendations;
    }
    
    let hasPhotoLoadIssue = false;
    let hasGestureIssue = false;
    let hasMemoryIssue = false;
    let hasCacheIssue = false;
    
    for (const issue of issues) {
      if (issue.includes('照片加载时间')) hasPhotoLoadIssue = true;
      if (issue.includes('手势响应时间')) hasGestureIssue = true;
      if (issue.includes('内存使用')) hasMemoryIssue = true;
      if (issue.includes('缓存命中率')) hasCacheIssue = true;
    }
    
    if (hasPhotoLoadIssue) {
      recommendations.push('建议优化图片加载策略，考虑使用更高效的图片格式或压缩算法');
    }
    
    if (hasGestureIssue) {
      recommendations.push('建议优化手势识别算法，减少计算复杂度');
    }
    
    if (hasMemoryIssue) {
      recommendations.push('建议清理图片缓存，释放不必要的内存占用');
    }
    
    if (hasCacheIssue) {
      recommendations.push('建议调整缓存策略，增加缓存大小或优化缓存算法');
    }
    
    return recommendations;
  }
  
  /**
   * 重置性能指标
   */
  resetMetrics(): void {
    this.metrics = {
      photoLoadTime: [],
      gestureResponseTime: [],
      imageOptimizationTime: [],
      memoryUsage: [],
      cacheHitRate: 0
    };
    
    console.info('性能指标已重置');
  }
  
  /**
   * 导出性能报告
   */
  exportPerformanceReport(): string {
    const stats = this.getPerformanceStats();
    const issues = this.checkPerformanceIssues();
    const recommendations = this.getPerformanceRecommendations();
    
    const report: PerformanceReport = {
      timestamp: new Date().toISOString(),
      healthScore: stats.healthScore,
      metrics: stats,
      issues: issues,
      recommendations: recommendations
    };
    
    return JSON.stringify(report, null, 2);
  }
}