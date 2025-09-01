import { abilityAccessCtrl, common, Permissions, Want } from '@kit.AbilityKit';
import { BusinessError } from '@ohos.base';

/**
 * 权限管理服务
 * 负责照片访问权限的申请和管理
 */
export class PermissionService {
  private static instance: PermissionService;
  private atManager: abilityAccessCtrl.AtManager;
  private context: common.UIAbilityContext | null = null;
  
  // 权限对话框状态管理
  private isRequestingPermission: boolean = false;
  private permissionDialogCallback?: (hide: boolean) => void;
  
  private constructor() {
    this.atManager = abilityAccessCtrl.createAtManager();
  }
  
  /**
   * 获取单例实例
   */
  static getInstance(): PermissionService {
    if (!PermissionService.instance) {
      PermissionService.instance = new PermissionService();
    }
    return PermissionService.instance;
  }
  
  /**
   * 设置应用上下文
   */
  setContext(context: common.UIAbilityContext): void {
    this.context = context;
  }
  
  /**
   * 设置权限对话框显示时的UI回调
   * @param callback 回调函数，参数为是否隐藏UI
   */
  setPermissionDialogCallback(callback: (hide: boolean) => void): void {
    this.permissionDialogCallback = callback;
  }
  
  /**
   * 检查是否正在申请权限
   */
  isRequestingPermissions(): boolean {
    return this.isRequestingPermission;
  }
  
  /**
   * 检查照片访问权限状态
   * @returns Promise<boolean> 权限状态
   */
  async checkPhotoPermissions(): Promise<boolean> {
    console.info('检查照片访问权限');
    
    if (!this.context) {
      console.error('PermissionService: Context not set');
      return false;
    }
    
    try {
      // 检查读取图像视频权限
      const readResult = await this.atManager.checkAccessToken(
        this.context.applicationInfo.accessTokenId,
        'ohos.permission.READ_IMAGEVIDEO'
      );
      
      // 检查写入图像视频权限
      const writeResult = await this.atManager.checkAccessToken(
        this.context.applicationInfo.accessTokenId,
        'ohos.permission.WRITE_IMAGEVIDEO'
      );
      
      const hasReadPermission = readResult === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
      const hasWritePermission = writeResult === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
      
      console.info(`权限检查结果: READ_IMAGEVIDEO=${hasReadPermission}, WRITE_IMAGEVIDEO=${hasWritePermission}`);
      
      return hasReadPermission && hasWritePermission;
    } catch (error) {
      console.error('检查权限时出错:', JSON.stringify(error));
      return false;
    }
  }
  
  /**
   * 申请照片访问权限
   * @returns Promise<boolean> 申请结果
   */
  async requestPhotoPermissions(): Promise<boolean> {
    if (!this.context) {
      console.error('PermissionService: Context not set');
      return false;
    }
    
    // 防止重复申请
    if (this.isRequestingPermission) {
      console.info('权限申请正在进行中，跳过重复申请');
      return false;
    }
    
    const permissions: Permissions[] = [
      'ohos.permission.READ_IMAGEVIDEO',
      'ohos.permission.WRITE_IMAGEVIDEO'
    ];
    
    try {
      console.info('开始申请照片访问权限...');
      this.isRequestingPermission = true;
      
      // 通知UI隐藏浮动元素
      if (this.permissionDialogCallback) {
        this.permissionDialogCallback(true);
      }
      
      // 稍微延迟以确保UI隐藏完成
      await new Promise<void>((resolve) => setTimeout(resolve, 200));
      
      const result = await this.atManager.requestPermissionsFromUser(
        this.context,
        permissions
      );
      
      // 检查所有权限是否都被授予
      const allGranted = result.authResults.every(authResult =>
        authResult === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED
      );
      
      if (allGranted) {
        console.info('照片访问权限申请成功');
      } else {
        console.warn('部分或全部权限被拒绝:', result.authResults);
      }
      
      return allGranted;
    } catch (error) {
      console.error('申请权限时出错:', JSON.stringify(error));
      return false;
    } finally {
      this.isRequestingPermission = false;
      
      // 延迟恢复UI显示，确保权限对话框完全消失
      setTimeout(() => {
        if (this.permissionDialogCallback) {
          this.permissionDialogCallback(false);
        }
      }, 500);
    }
  }
  
  /**
   * 打开应用设置页面
   * 使用startAbility方式打开系统设置页面
   */
  async openAppSettings(): Promise<void> {
    if (!this.context) {
      console.error('PermissionService: Context not set');
      return;
    }
    
    try {
      console.info('使用startAbility打开应用设置页面...');
      
      const want: Want = {
        bundleName: 'com.huawei.hmos.settings',
        abilityName: 'com.huawei.hmos.settings.MainAbility',
        uri: 'application_info_entry',
        parameters: {
          pushParams: this.context.applicationInfo.name
        }
      };
      
      await this.context.startAbility(want);
      console.info('成功启动设置页面');
      
    } catch (error) {
      console.error('打开应用设置页面失败:', JSON.stringify(error));
      
      // 备用方案：使用旧的API
      try {
        console.info('使用备用方案打开设置...');
        await this.atManager.requestPermissionOnSetting(this.context, []);
      } catch (fallbackError) {
        console.error('备用方案也失败:', JSON.stringify(fallbackError));
      }
    }
  }
  
  /**
   * 检查特定权限状态
   * @param permission 权限名称
   * @returns Promise<boolean> 权限状态
   */
  async checkPermission(permission: Permissions): Promise<boolean> {
    if (!this.context) {
      return false;
    }
    
    try {
      const result = await this.atManager.checkAccessToken(
        this.context.applicationInfo.accessTokenId,
        permission
      );
      
      return result === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
    } catch (error) {
      console.error(`检查权限 ${permission} 失败:`, JSON.stringify(error));
      return false;
    }
  }
  
  /**
   * 获取权限申请建议
   * 根据当前权限状态返回用户友好的建议
   */
  async getPermissionAdvice(): Promise<string> {
    const hasPermissions = await this.checkPhotoPermissions();
    
    if (hasPermissions) {
      return 'PhotoPicker模式可用，请点击"选择照片"来选择照片';
    }
    
    return '请使用"选择照片"功能来访问您的照片，或者点击"生成测试照片"创建测试图片';
  }
}