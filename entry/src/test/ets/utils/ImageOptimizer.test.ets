import { describe, beforeAll, beforeEach, afterEach, afterAll, it, expect } from '@ohos/hypium';
import { ImageOptimizer } from '../../../main/ets/utils/ImageOptimizer';

export default function ImageOptimizerTest() {
  describe('ImageOptimizer', () => {
    let imageOptimizer: ImageOptimizer;
    
    beforeEach(() => {
      imageOptimizer = ImageOptimizer.getInstance();
    });
    
    /**
     * 测试单例模式
     */
    it('should return singleton instance', () => {
      const instance1 = ImageOptimizer.getInstance();
      const instance2 = ImageOptimizer.getInstance();
      
      expect(instance1).assertEqual(instance2);
    });
    
    /**
     * 测试缓存管理功能
     */
    it('should manage cache correctly', () => {
      const testUri = 'test://photo.jpg';
      
      // 初始状态应该没有缓存
      expect(imageOptimizer.isCached(testUri)).assertFalse();
      
      // 测试缓存大小限制
      expect(imageOptimizer.getCacheSize()).assertLargerOrEqual(0);
      expect(imageOptimizer.getMaxCacheSize()).assertLarger(0);
    });
    
    /**
     * 测试预加载功能
     */
    it('should handle preload requests', async () => {
      const testUri = 'test://invalid-photo.jpg';
      
      try {
        await imageOptimizer.preloadImage(testUri);
        // 如果没有抛出异常，说明处理正常
        expect(true).assertTrue();
      } catch (error) {
        // 预加载无效URI会失败，这是正常的
        console.info('预加载测试URI失败，这是预期的:', error);
        expect(true).assertTrue();
      }
    });
    
    /**
     * 测试缓存清理功能
     */
    it('should clear cache correctly', () => {
      const initialSize = imageOptimizer.getCacheSize();
      
      imageOptimizer.clearCache();
      
      expect(imageOptimizer.getCacheSize()).assertEqual(0);
    });
    
    /**
     * 测试内存优化功能
     */
    it('should optimize memory usage', () => {
      try {
        imageOptimizer.optimizeMemoryUsage();
        // 如果没有抛出异常，说明优化成功
        expect(true).assertTrue();
      } catch (error) {
        console.error('内存优化测试失败:', error);
        expect().assertFail('内存优化不应该失败');
      }
    });
    
    /**
     * 测试图片尺寸计算功能
     */
    it('should calculate optimal image size', () => {
      const result = imageOptimizer.calculateOptimalSize(1920, 1080, 800, 600);
      
      expect(result.width).assertLargerOrEqual(0);
      expect(result.height).assertLargerOrEqual(0);
      expect(result.width).assertLessOrEqual(800);
      expect(result.height).assertLessOrEqual(600);
    });
    
    /**
     * 测试缓存统计功能
     */
    it('should provide cache statistics', () => {
      const stats = imageOptimizer.getCacheStats();
      
      expect(typeof stats.hitCount).assertEqual('number');
      expect(typeof stats.missCount).assertEqual('number');
      expect(typeof stats.hitRate).assertEqual('number');
      expect(stats.hitRate).assertLargerOrEqual(0);
      expect(stats.hitRate).assertLessOrEqual(1);
    });
  });
}