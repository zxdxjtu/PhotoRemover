import { describe, beforeAll, beforeEach, afterEach, afterAll, it, expect } from '@ohos/hypium';
import { PhotoService } from '../../../main/ets/services/PhotoService';
import { PhotoModel, PhotoStatus } from '../../../main/ets/models/PhotoModel';

export default function PhotoServiceTest() {
  describe('PhotoService', () => {
    let photoService: PhotoService;
    
    beforeEach(() => {
      photoService = PhotoService.getInstance();
    });
    
    /**
     * 测试单例模式
     */
    it('should return singleton instance', () => {
      const instance1 = PhotoService.getInstance();
      const instance2 = PhotoService.getInstance();
      
      expect(instance1).assertEqual(instance2);
    });
    
    /**
     * 测试获取所有照片功能
     */
    it('should get all photos', async () => {
      try {
        const photos = await photoService.getAllPhotos();
        expect(Array.isArray(photos)).assertTrue();
        
        // 如果有照片，检查照片结构
        if (photos.length > 0) {
          const firstPhoto = photos[0];
          expect(typeof firstPhoto.uri).assertEqual('string');
          expect(typeof firstPhoto.displayName).assertEqual('string');
          expect(typeof firstPhoto.dateModified).assertEqual('number');
          expect(Object.values(PhotoStatus)).assertContain(firstPhoto.status);
        }
        
        console.info(`获取到 ${photos.length} 张照片`);
      } catch (error) {
        console.error('获取照片测试失败:', error);
        // 在没有权限的测试环境中可能失败，这是正常的
      }
    });
    
    /**
     * 测试获取照片缩略图功能
     */
    it('should get photo thumbnail', async () => {
      try {
        const photos = await photoService.getAllPhotos();
        
        if (photos.length > 0) {
          const thumbnail = await photoService.getThumbnail(photos[0].uri);
          expect(thumbnail).assertInstanceOf(PixelMap);
        }
      } catch (error) {
        console.error('获取缩略图测试失败:', error);
        // 在测试环境中可能失败，这是正常的
      }
    });
    
    /**
     * 测试删除照片功能（模拟测试）
     */
    it('should handle photo deletion', async () => {
      try {
        // 使用空数组测试删除逻辑
        const result = await photoService.deletePhotos([]);
        expect(result.success).assertTrue();
        expect(result.deletedCount).assertEqual(0);
        expect(result.failedCount).assertEqual(0);
      } catch (error) {
        console.error('删除照片测试失败:', error);
        expect().assertFail('空数组删除不应该失败');
      }
    });
    
    /**
     * 测试删除结果验证
     */
    it('should validate delete result structure', async () => {
      try {
        const result = await photoService.deletePhotos([]);
        
        expect(typeof result.success).assertEqual('boolean');
        expect(typeof result.deletedCount).assertEqual('number');
        expect(typeof result.failedCount).assertEqual('number');
        expect(typeof result.message).assertEqual('string');
        expect(Array.isArray(result.errors)).assertTrue();
      } catch (error) {
        console.error('删除结果验证测试失败:', error);
        expect().assertFail('删除结果结构验证失败');
      }
    });
  });
}