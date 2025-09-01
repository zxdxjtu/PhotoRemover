/**
 * 手势状态模型
 */
export interface GestureState {
  startX: number;               // 起始X坐标
  startY: number;               // 起始Y坐标
  deltaX: number;               // X轴偏移量
  deltaY: number;               // Y轴偏移量
  direction: GestureDirection;  // 手势方向
  progress: number;             // 手势进度(0-1)
  isActive: boolean;            // 手势激活状态
  velocity: number;             // 手势速度
}

/**
 * 手势方向枚举
 */
export enum GestureDirection {
  NONE = 'none',
  LEFT = 'left',     // 左滑删除
  RIGHT = 'right',
  UP = 'up',         // 上滑保留
  DOWN = 'down'
}

/**
 * 手势操作类型
 */
export enum GestureAction {
  DELETE = 'delete',  // 删除操作
  KEEP = 'keep',      // 保留操作
  NONE = 'none'       // 无操作
}

/**
 * 手势配置参数
 */
export interface GestureConfig {
  horizontalThreshold: number;  // 水平滑动阈值 (像素)
  verticalThreshold: number;    // 垂直滑动阈值 (像素)
  triggerRatio: number;         // 触发比例 (0-1)
  velocityThreshold: number;    // 速度阈值 (像素/秒)
  minDistance: number;          // 最小识别距离 (像素)
}

/**
 * 验证结果
 */
export interface ValidationResult {
  isValid: boolean;            // 是否有效
  errors: string[];           // 错误信息列表
}