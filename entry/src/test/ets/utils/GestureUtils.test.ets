import { describe, beforeAll, beforeEach, afterEach, afterAll, it, expect } from '@ohos/hypium';
import { GestureUtils } from '../../../main/ets/utils/GestureUtils';
import { GestureDirection } from '../../../main/ets/models/GestureModel';

export default function GestureUtilsTest() {
  describe('GestureUtils', () => {
    
    /**
     * 测试方向计算功能
     */
    it('should calculate gesture direction correctly', () => {
      // 测试左滑
      expect(GestureUtils.calculateDirection(-100, 20)).assertEqual(GestureDirection.LEFT);
      
      // 测试右滑
      expect(GestureUtils.calculateDirection(100, 20)).assertEqual(GestureDirection.RIGHT);
      
      // 测试上滑
      expect(GestureUtils.calculateDirection(20, -100)).assertEqual(GestureDirection.UP);
      
      // 测试下滑
      expect(GestureUtils.calculateDirection(20, 100)).assertEqual(GestureDirection.DOWN);
      
      // 测试无效手势（移动距离太小）
      expect(GestureUtils.calculateDirection(5, 5)).assertEqual(GestureDirection.NONE);
    });
    
    /**
     * 测试进度计算功能
     */
    it('should calculate gesture progress correctly', () => {
      const maxDistance = 300;
      
      // 测试进度计算
      expect(GestureUtils.calculateProgress(0, maxDistance)).assertEqual(0);
      expect(GestureUtils.calculateProgress(150, maxDistance)).assertEqual(0.5);
      expect(GestureUtils.calculateProgress(300, maxDistance)).assertEqual(1);
      
      // 测试超出最大值的情况
      expect(GestureUtils.calculateProgress(450, maxDistance)).assertEqual(1);
      
      // 测试负值
      expect(GestureUtils.calculateProgress(-150, maxDistance)).assertEqual(0.5);
    });
    
    /**
     * 测试手势触发判断功能
     */
    it('should determine gesture trigger correctly', () => {
      const maxDistance = 300;
      
      // 测试距离触发
      expect(GestureUtils.shouldTriggerGesture(200, 0, maxDistance)).assertTrue();
      
      // 测试速度触发
      expect(GestureUtils.shouldTriggerGesture(50, 1500, maxDistance)).assertTrue();
      
      // 测试不触发的情况
      expect(GestureUtils.shouldTriggerGesture(50, 200, maxDistance)).assertFalse();
      
      // 测试边界情况
      expect(GestureUtils.shouldTriggerGesture(120, 1000, maxDistance)).assertTrue(); // 刚好达到距离阈值
      expect(GestureUtils.shouldTriggerGesture(119, 1000, maxDistance)).assertTrue(); // 速度足够
    });
    
    /**
     * 测试手势有效性检查功能
     */
    it('should check gesture validity correctly', () => {
      // 测试有效手势
      expect(GestureUtils.isValidGesture(-100, 20)).assertTrue(); // 左滑
      expect(GestureUtils.isValidGesture(20, -100)).assertTrue(); // 上滑
      
      // 测试无效手势
      expect(GestureUtils.isValidGesture(5, 5)).assertFalse(); // 移动距离太小
      expect(GestureUtils.isValidGesture(100, 20)).assertFalse(); // 右滑（不支持）
      expect(GestureUtils.isValidGesture(20, 100)).assertFalse(); // 下滑（不支持）
    });
    
    /**
     * 测试手势强度计算功能
     */
    it('should calculate gesture intensity correctly', () => {
      // 测试不同强度的计算
      expect(GestureUtils.calculateGestureIntensity(50, 500, 300)).assertClose(0.33, 0.01);
      expect(GestureUtils.calculateGestureIntensity(150, 1000, 300)).assertClose(0.83, 0.01);
      expect(GestureUtils.calculateGestureIntensity(300, 2000, 300)).assertEqual(1);
      
      // 测试边界情况
      expect(GestureUtils.calculateGestureIntensity(0, 0, 300)).assertEqual(0);
    });
    
    /**
     * 测试阈值常量
     */
    it('should have correct threshold constants', () => {
      expect(GestureUtils.MIN_DISTANCE_THRESHOLD).assertLarger(0);
      expect(GestureUtils.TRIGGER_DISTANCE_RATIO).assertLarger(0);
      expect(GestureUtils.TRIGGER_DISTANCE_RATIO).assertLess(1);
      expect(GestureUtils.TRIGGER_VELOCITY_THRESHOLD).assertLarger(0);
    });
  });
}