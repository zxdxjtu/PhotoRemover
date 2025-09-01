/**
 * 应用全局状态模型
 */
export interface AppState {
  currentPhotoIndex: number;     // 当前照片索引
  totalPhotos: number;           // 照片总数
  processedCount: number;        // 已处理数量
  markedDeleteCount: number;     // 标记删除数量
  keptCount: number;            // 保留数量
  isLoading: boolean;           // 加载状态
  hasPermission: boolean;       // 权限状态
  errorMessage?: string;        // 错误信息
}

/**
 * 用户偏好设置
 */
export interface UserPreferences {
  theme: ThemeMode;             // 主题模式
  gestureThreshold: number;     // 手势阈值 (0.1-0.5)
  enableHaptic: boolean;        // 启用触觉反馈
  enableAnimation: boolean;     // 启用动画效果
  autoDeleteAfterDays: number;  // 自动删除天数 (0=立即删除)
}

/**
 * 主题模式枚举
 */
export enum ThemeMode {
  LIGHT = 'light',
  DARK = 'dark',
  SYSTEM = 'system'
}

/**
 * 应用页面枚举
 */
export enum AppPage {
  WELCOME = 'welcome',          // 欢迎页面
  PHOTO_SELECTION = 'selection', // 照片选择页面
  PHOTO_COMPLETION = 'completion' // 照片完成页面
}