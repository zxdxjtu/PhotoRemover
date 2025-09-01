import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { abilityAccessCtrl, PermissionRequestResult, Permissions } from '@kit.AbilityKit';
import { PermissionService } from '../services/PermissionService';
import { PhotoService } from '../services/PhotoService';

const DOMAIN = 0x0000;

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    hilog.info(DOMAIN, 'PhotoRemover', '%{public}s', 'Ability onCreate');
    
    // 初始化服务（不包括权限申请）
    this.initializeServices();
  }
  
  private async initializeServices(): Promise<void> {
    try {
      // 初始化权限服务
      const permissionService = PermissionService.getInstance();
      permissionService.setContext(this.context);
      
      // 不在启动时申请权限，而是等页面需要时再申请
      // 这样可以避免权限对话框在UI完全加载前出现
      
      // 初始化照片服务
      const photoService = PhotoService.getInstance();
      
      hilog.info(DOMAIN, 'PhotoRemover', 'Services initialized successfully (without permission request)');
    } catch (error) {
      hilog.error(DOMAIN, 'PhotoRemover', 'Failed to initialize services: %{public}s', JSON.stringify(error));
    }
  }
  
  /**
   * 申请必要的权限
   */
  private async requestRequiredPermissions(): Promise<void> {
    try {
      const atManager = abilityAccessCtrl.createAtManager();
      const permissions: Permissions[] = [
        'ohos.permission.READ_IMAGEVIDEO',
        'ohos.permission.WRITE_IMAGEVIDEO'
      ];
      
      // 检查权限状态
      for (const permission of permissions) {
        const grantStatus = await atManager.checkAccessToken(
          this.context.applicationInfo.accessTokenId, 
          permission
        );
        
        if (grantStatus !== abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED) {
          hilog.info(DOMAIN, 'PhotoRemover', '权限未授予，开始申请: %{public}s', permission);
          
          // 申请权限
          const result: PermissionRequestResult = await atManager.requestPermissionsFromUser(
            this.context, 
            permissions
          );
          
          if (result.authResults.length > 0 && result.authResults[0] === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED) {
            hilog.info(DOMAIN, 'PhotoRemover', '权限申请成功: %{public}s', permission);
          } else {
            hilog.warn(DOMAIN, 'PhotoRemover', '权限申请被拒绝: %{public}s', permission);
          }
          break;
        } else {
          hilog.info(DOMAIN, 'PhotoRemover', '权限已授予: %{public}s', permission);
        }
      }
    } catch (error) {
      hilog.error(DOMAIN, 'PhotoRemover', '权限申请失败: %{public}s', JSON.stringify(error));
    }
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    // Main window is created, set main page for this ability
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageCreate');

    // 配置全屏沉浸式体验
    this.setupImmersiveMode(windowStage);

    windowStage.loadContent('pages/PhotoSelectionPage', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, 'testTag', 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, 'testTag', 'Succeeded in loading the content.');
    });
  }

  /**
   * 配置全屏沉浸式模式
   */
  private async setupImmersiveMode(windowStage: window.WindowStage): Promise<void> {
    try {
      const mainWindow = windowStage.getMainWindowSync();
      
      // 设置全屏模式
      await mainWindow.setWindowLayoutFullScreen(true);
      
      // 隐藏状态栏和导航栏
      await mainWindow.setWindowSystemBarEnable([]);
      
      // 设置状态栏和导航栏属性（如果需要显示）
      await mainWindow.setWindowSystemBarProperties({
        statusBarColor: '#00000000',
        navigationBarColor: '#00000000',
        statusBarContentColor: '#FFFFFF',
        navigationBarContentColor: '#FFFFFF'
      });
      
      hilog.info(DOMAIN, 'PhotoRemover', 'Immersive mode setup successfully');
    } catch (error) {
      hilog.error(DOMAIN, 'PhotoRemover', 'Failed to setup immersive mode: %{public}s', JSON.stringify(error));
    }
  }

  onWindowStageDestroy(): void {
    // Main window is destroyed, release UI related resources
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    // Ability has brought to foreground
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onForeground');
  }

  onBackground(): void {
    // Ability has back to background
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onBackground');
  }
}