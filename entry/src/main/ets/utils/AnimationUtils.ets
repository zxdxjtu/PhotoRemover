import { GestureDirection } from '../models/GestureModel';

/**
 * 位置偏移接口
 */
interface OffsetPosition {
  x: number;
  y: number;
}

/**
 * 动画工具类
 * 提供各种动画效果的创建和执行
 */
export class AnimationUtils {
  
  /**
   * 创建弹性动画曲线
   */
  static createSpringCurve(): Curve {
    return Curve.EaseInOut;
  }
  
  /**
   * 获取预定义动画曲线
   */
  static getCurve(type: string): Curve {
    switch (type) {
      case 'ease':
        return Curve.Ease;
      case 'easeIn':
        return Curve.EaseIn;
      case 'easeOut':
        return Curve.EaseOut;
      case 'easeInOut':
        return Curve.EaseInOut;
      case 'linear':
        return Curve.Linear;
      default:
        return Curve.Ease;
    }
  }
  
  /**
   * 创建手势动画选项
   */
  static createGestureAnimation(duration: number = 300): AnimateParam {
    return {
      duration: duration,
      curve: AnimationUtils.getCurve('easeOut'),
      playMode: PlayMode.Normal,
      onFinish: () => {
        console.info('手势动画完成');
      }
    };
  }
  
  /**
   * 创建滑动退出动画
   */
  static createSlideOutAnimation(direction: GestureDirection, duration: number = 250): AnimateParam {
    return {
      duration: duration,
      curve: AnimationUtils.getCurve('easeIn'),
      playMode: PlayMode.Normal,
      onFinish: () => {
        console.info(`滑动退出动画完成: ${direction}`);
      }
    };
  }
  
  /**
   * 创建弹回动画
   */
  static createBounceBackAnimation(duration: number = 200): AnimateParam {
    return {
      duration: duration,
      curve: AnimationUtils.createSpringCurve(),
      playMode: PlayMode.Normal,
      onFinish: () => {
        console.info('弹回动画完成');
      }
    };
  }
  
  /**
   * 执行动画
   */
  static animateTo(options: AnimateParam, callback: () => void): void {
    try {
      animateTo(options, callback);
    } catch (error) {
      console.error('执行动画失败:', JSON.stringify(error));
    }
  }
  
  /**
   * 创建渐变动画
   */
  static createFadeAnimation(duration: number = 300, fadeIn: boolean = true): AnimateParam {
    return {
      duration: duration,
      curve: AnimationUtils.getCurve('linear'),
      playMode: PlayMode.Normal,
      onFinish: () => {
        console.info(`渐变动画完成: ${fadeIn ? '渐入' : '渐出'}`);
      }
    };
  }
  
  /**
   * 创建缩放动画
   */
  static createScaleAnimation(duration: number = 200, fromScale: number = 1, toScale: number = 0.8): AnimateParam {
    return {
      duration: duration,
      curve: AnimationUtils.getCurve('easeInOut'),
      playMode: PlayMode.Normal,
      onFinish: () => {
        console.info(`缩放动画完成: ${fromScale} -> ${toScale}`);
      }
    };
  }
  
  /**
   * 获取手势方向的偏移量
   */
  static getOffsetForDirection(direction: GestureDirection, distance: number): OffsetPosition {
    switch (direction) {
      case GestureDirection.LEFT: {
        const leftOffset: OffsetPosition = { x: -distance, y: 0 };
        return leftOffset;
      }
      case GestureDirection.RIGHT: {
        const rightOffset: OffsetPosition = { x: distance, y: 0 };
        return rightOffset;
      }
      case GestureDirection.UP: {
        const upOffset: OffsetPosition = { x: 0, y: -distance };
        return upOffset;
      }
      case GestureDirection.DOWN: {
        const downOffset: OffsetPosition = { x: 0, y: distance };
        return downOffset;
      }
      default: {
        const defaultOffset: OffsetPosition = { x: 0, y: 0 };
        return defaultOffset;
      }
    }
  }
  
  /**
   * 创建组合动画序列
   */
  static createAnimationSequence(animations: AnimateParam[]): void {
    let currentIndex = 0;
    
    const executeNext = (): void => {
      if (currentIndex >= animations.length) {
        console.info('动画序列执行完成');
        return;
      }
      
      const currentAnimation = animations[currentIndex];
      const originalFinish = currentAnimation.onFinish;
      
      currentAnimation.onFinish = () => {
        if (originalFinish) {
          originalFinish();
        }
        currentIndex++;
        executeNext();
      };
      
      animateTo(currentAnimation, () => {
        // 动画执行体由外部提供
      });
    };
    
    executeNext();
  }
  
  /**
   * 停止所有动画
   */
  static stopAllAnimations(): void {
    try {
      // HarmonyOS中停止动画的方法可能不同，这里提供一个占位实现
      console.info('停止所有动画');
    } catch (error) {
      console.error('停止动画失败:', JSON.stringify(error));
    }
  }
  
  /**
   * 创建页面转场动画
   */
  static createPageTransition(type: 'slideIn' | 'slideOut' | 'fadeIn' | 'fadeOut'): AnimateParam {
    const baseOptions: AnimateParam = {
      duration: 300,
      curve: AnimationUtils.getCurve('easeInOut'),
      playMode: PlayMode.Normal
    };
    
    switch (type) {
      case 'slideIn': {
        const slideInOptions: AnimateParam = {
          duration: 250,
          curve: AnimationUtils.getCurve('easeOut'),
          playMode: PlayMode.Normal
        };
        return slideInOptions;
      }
      case 'slideOut': {
        const slideOutOptions: AnimateParam = {
          duration: 200,
          curve: AnimationUtils.getCurve('easeIn'),
          playMode: PlayMode.Normal
        };
        return slideOutOptions;
      }
      case 'fadeIn':
      case 'fadeOut': {
        const fadeOptions: AnimateParam = {
          duration: 300,
          curve: AnimationUtils.getCurve('linear'),
          playMode: PlayMode.Normal
        };
        return fadeOptions;
      }
      default:
        return baseOptions;
    }
  }

  /**
   * 执行照片滑出动画
   */
  static animatePhotoTransition(direction: GestureDirection, onComplete: () => void): void {
    const animation = AnimationUtils.createSlideOutAnimation(direction);
    AnimationUtils.animateTo(animation, onComplete);
  }

  /**
   * 执行回弹动画
   */
  static animateBounceBack(onComplete: () => void): void {
    const animation = AnimationUtils.createBounceBackAnimation();
    AnimationUtils.animateTo(animation, onComplete);
  }
}