/**
 * ViewModel基类
 * 提供通用的生命周期管理和错误处理
 */
export abstract class ViewModelBase {
  protected isInitialized: boolean = false;
  protected isDestroyed: boolean = false;
  
  /**
   * 初始化ViewModel
   * 子类需要重写此方法实现具体初始化逻辑
   */
  async initialize(): Promise<void> {
    if (this.isInitialized) {
      return;
    }
    
    try {
      await this.onInitialize();
      this.isInitialized = true;
    } catch (error) {
      this.handleError('初始化失败', error);
      throw error;
    }
  }
  
  /**
   * 销毁ViewModel
   * 清理资源和取消订阅
   */
  destroy(): void {
    if (this.isDestroyed) {
      return;
    }
    
    try {
      this.onDestroy();
      this.isDestroyed = true;
    } catch (error) {
      this.handleError('销毁失败', error);
    }
  }
  
  /**
   * 子类重写：具体初始化逻辑
   */
  protected abstract onInitialize(): Promise<void>;
  
  /**
   * 子类重写：具体销毁逻辑
   */
  protected abstract onDestroy(): void;
  
  /**
   * 统一错误处理
   */
  protected handleError(message: string, error: any): void {
    const errorMessage = error?.message || error || '未知错误';
    console.error(`[${this.constructor.name}] ${message}:`, errorMessage);
    
    // 这里可以添加全局错误上报逻辑
    this.reportError(message, errorMessage);
  }
  
  /**
   * 错误上报（可扩展）
   */
  protected reportError(message: string, error: string): void {
    // TODO: 实现错误上报逻辑
    // 可以发送到分析平台或日志服务
  }
  
  /**
   * 检查是否已初始化
   */
  protected ensureInitialized(): void {
    if (!this.isInitialized) {
      throw new Error(`${this.constructor.name} 尚未初始化`);
    }
    
    if (this.isDestroyed) {
      throw new Error(`${this.constructor.name} 已被销毁`);
    }
  }
  
  /**
   * 安全执行异步操作
   */
  protected async safeExecute<T>(
    operation: () => Promise<T>,
    fallback?: T,
    errorMessage?: string
  ): Promise<T | undefined> {
    try {
      this.ensureInitialized();
      return await operation();
    } catch (error) {
      this.handleError(errorMessage || '操作执行失败', error);
      return fallback;
    }
  }
}