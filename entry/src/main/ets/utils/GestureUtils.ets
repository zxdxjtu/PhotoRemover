import { GestureDirection, GestureAction, GestureConfig, ValidationResult } from '../models/GestureModel';

/**
 * 手势识别工具类
 * 提供手势方向识别、进度计算等功能
 */
export class GestureUtils {
  // 默认手势配置
  static readonly DEFAULT_CONFIG: GestureConfig = {
    horizontalThreshold: 100,    // 水平滑动阈值
    verticalThreshold: 120,      // 垂直滑动阈值  
    triggerRatio: 0.3,           // 触发比例
    velocityThreshold: 500,      // 速度阈值 (像素/秒)
    minDistance: 10              // 最小识别距离
  };
  
  /**
   * 创建照片滑动手势配置
   * @param onStart 手势开始回调
   * @param onUpdate 手势更新回调
   * @param onEnd 手势结束回调
   * @returns 手势配置对象
   */
  static createPhotoSwipeGesture(
    onStart: (event: GestureEvent) => void,
    onUpdate: (event: GestureEvent) => void,
    onEnd: (event: GestureEvent) => void
  ): PanGestureInterface {
    return PanGesture({
      fingers: 1,                           // 单指手势
      direction: PanDirection.All,          // 全方向
      distance: GestureUtils.DEFAULT_CONFIG.minDistance  // 最小识别距离
    })
    .onActionStart(onStart)
    .onActionUpdate(onUpdate)
    .onActionEnd(onEnd);
  }
  
  /**
   * 计算手势方向
   * @param deltaX X轴偏移量
   * @param deltaY Y轴偏移量
   * @returns 手势方向
   */
  static calculateDirection(deltaX: number, deltaY: number): GestureDirection {
    const absX = Math.abs(deltaX);
    const absY = Math.abs(deltaY);
    
    // 判断主要方向
    if (absX > absY) {
      return deltaX > 0 ? GestureDirection.RIGHT : GestureDirection.LEFT;
    } else {
      return deltaY > 0 ? GestureDirection.DOWN : GestureDirection.UP;
    }
  }
  
  /**
   * 计算手势进度
   * @param delta 偏移量
   * @param screenSize 屏幕尺寸
   * @param config 手势配置
   * @returns 进度值 (0-1)
   */
  static calculateProgress(
    delta: number,
    screenSize: number,
    config: GestureConfig = GestureUtils.DEFAULT_CONFIG
  ): number {
    const distance = Math.abs(delta);
    const triggerDistance = screenSize * config.triggerRatio;
    const progress = distance / triggerDistance;
    
    return Math.min(progress, 1.0);
  }
  
  /**
   * 判断是否应该触发手势操作
   * @param delta 偏移量
   * @param velocity 速度
   * @param screenSize 屏幕尺寸
   * @param config 手势配置
   * @returns 是否应该触发
   */
  static shouldTriggerGesture(
    delta: number,
    velocity: number,
    screenSize: number,
    config: GestureConfig = GestureUtils.DEFAULT_CONFIG
  ): boolean {
    const distance = Math.abs(delta);
    const triggerDistance = screenSize * config.triggerRatio;
    const absVelocity = Math.abs(velocity);
    
    // 距离足够或速度足够快
    return distance >= triggerDistance || absVelocity >= config.velocityThreshold;
  }
  
  /**
   * 根据手势方向获取对应的操作类型
   * @param direction 手势方向
   * @returns 操作类型
   */
  static getActionFromDirection(direction: GestureDirection): GestureAction {
    switch (direction) {
      case GestureDirection.LEFT:
        return GestureAction.DELETE;
      case GestureDirection.UP:
        return GestureAction.KEEP;
      default:
        return GestureAction.NONE;
    }
  }
  
  /**
   * 计算手势的置信度
   * @param deltaX X轴偏移量
   * @param deltaY Y轴偏移量
   * @param velocity 速度
   * @returns 置信度 (0-1)
   */
  static calculateConfidence(
    deltaX: number,
    deltaY: number,
    velocity: number
  ): number {
    const absX = Math.abs(deltaX);
    const absY = Math.abs(deltaY);
    const totalDistance = Math.sqrt(deltaX * deltaX + deltaY * deltaY);
    
    if (totalDistance === 0) {
      return 0;
    }
    
    // 计算方向一致性 (主方向偏移 / 总偏移)
    const directionConsistency = Math.max(absX, absY) / totalDistance;
    
    // 考虑速度因素
    const velocityFactor = Math.min(Math.abs(velocity) / 1000, 1);
    
    // 综合置信度
    const confidence = (directionConsistency * 0.7) + (velocityFactor * 0.3);
    
    return Math.min(confidence, 1.0);
  }
  
  /**
   * 获取手势描述文本
   * @param direction 手势方向
   * @returns 描述文本
   */
  static getGestureDescription(direction: GestureDirection): string {
    switch (direction) {
      case GestureDirection.LEFT:
        return '左滑删除';
      case GestureDirection.RIGHT:
        return '右滑';
      case GestureDirection.UP:
        return '上滑保留';
      case GestureDirection.DOWN:
        return '下滑';
      default:
        return '未知手势';
    }
  }
  
  /**
   * 验证手势配置参数
   * @param config 手势配置
   * @returns 验证结果
   */
  static validateConfig(config: GestureConfig): ValidationResult {
    const errors: string[] = [];
    
    if (config.horizontalThreshold <= 0) {
      errors.push('水平阈值必须大于0');
    }
    
    if (config.verticalThreshold <= 0) {
      errors.push('垂直阈值必须大于0');
    }
    
    if (config.triggerRatio <= 0 || config.triggerRatio > 1) {
      errors.push('触发比例必须在0-1之间');
    }
    
    if (config.velocityThreshold < 0) {
      errors.push('速度阈值不能为负数');
    }
    
    if (config.minDistance <= 0) {
      errors.push('最小识别距离必须大于0');
    }
    
    const result: ValidationResult = {
      isValid: errors.length === 0,
      errors: errors
    };
    
    return result;
  }
  
  /**
   * 创建自定义手势配置
   * @param options 配置选项
   * @returns 手势配置
   */
  static createConfig(options: Partial<GestureConfig>): GestureConfig {
    const config: GestureConfig = {
      horizontalThreshold: GestureUtils.DEFAULT_CONFIG.horizontalThreshold,
      verticalThreshold: GestureUtils.DEFAULT_CONFIG.verticalThreshold,
      triggerRatio: GestureUtils.DEFAULT_CONFIG.triggerRatio,
      velocityThreshold: GestureUtils.DEFAULT_CONFIG.velocityThreshold,
      minDistance: GestureUtils.DEFAULT_CONFIG.minDistance
    };
    
    if (options.horizontalThreshold !== undefined) config.horizontalThreshold = options.horizontalThreshold;
    if (options.verticalThreshold !== undefined) config.verticalThreshold = options.verticalThreshold;
    if (options.triggerRatio !== undefined) config.triggerRatio = options.triggerRatio;
    if (options.velocityThreshold !== undefined) config.velocityThreshold = options.velocityThreshold;
    if (options.minDistance !== undefined) config.minDistance = options.minDistance;
    
    return config;
  }
}