import { describe, beforeAll, beforeEach, afterEach, afterAll, it, expect } from '@ohos/hypium';
import { PhotoModel, PhotoStatus, createPhotoModel } from '../../../main/ets/models/PhotoModel';

export default function PhotoModelTest() {
  describe('PhotoModel', () => {
    
    /**
     * 测试PhotoModel创建功能
     */
    it('should create PhotoModel correctly', () => {
      const photoData = {
        uri: 'content://media/photo/123',
        displayName: 'test_photo.jpg',
        dateModified: 1640995200000, // 2022-01-01
        size: 1024000,
        mimeType: 'image/jpeg',
        width: 1920,
        height: 1080
      };
      
      const photo = createPhotoModel(photoData);
      
      expect(photo.uri).assertEqual(photoData.uri);
      expect(photo.displayName).assertEqual(photoData.displayName);
      expect(photo.dateModified).assertEqual(photoData.dateModified);
      expect(photo.size).assertEqual(photoData.size);
      expect(photo.mimeType).assertEqual(photoData.mimeType);
      expect(photo.width).assertEqual(photoData.width);
      expect(photo.height).assertEqual(photoData.height);
      expect(photo.status).assertEqual(PhotoStatus.UNPROCESSED);
    });
    
    /**
     * 测试PhotoModel默认值
     */
    it('should use default values when not provided', () => {
      const photoData = {
        uri: 'content://media/photo/123',
        displayName: 'test_photo.jpg',
        dateModified: 1640995200000
      };
      
      const photo = createPhotoModel(photoData);
      
      expect(photo.size).assertEqual(0);
      expect(photo.mimeType).assertEqual('');
      expect(photo.width).assertEqual(0);
      expect(photo.height).assertEqual(0);
    });
    
    /**
     * 测试PhotoStatus枚举
     */
    it('should have correct PhotoStatus values', () => {
      expect(PhotoStatus.UNPROCESSED).assertEqual('unprocessed');
      expect(PhotoStatus.MARKED_DELETE).assertEqual('marked_delete');
      expect(PhotoStatus.KEPT).assertEqual('kept');
      expect(PhotoStatus.DELETED).assertEqual('deleted');
    });
    
    /**
     * 测试照片状态转换
     */
    it('should handle status transitions correctly', () => {
      const photo = createPhotoModel({
        uri: 'test://photo.jpg',
        displayName: 'photo.jpg',
        dateModified: Date.now()
      });
      
      // 初始状态
      expect(photo.status).assertEqual(PhotoStatus.UNPROCESSED);
      
      // 标记删除
      photo.status = PhotoStatus.MARKED_DELETE;
      expect(photo.status).assertEqual(PhotoStatus.MARKED_DELETE);
      
      // 保留
      photo.status = PhotoStatus.KEPT;
      expect(photo.status).assertEqual(PhotoStatus.KEPT);
      
      // 已删除
      photo.status = PhotoStatus.DELETED;
      expect(photo.status).assertEqual(PhotoStatus.DELETED);
    });
    
    /**
     * 测试照片信息验证
     */
    it('should validate photo information', () => {
      const validPhoto = createPhotoModel({
        uri: 'content://media/photo/123',
        displayName: 'valid_photo.jpg',
        dateModified: Date.now(),
        size: 1024000,
        mimeType: 'image/jpeg',
        width: 1920,
        height: 1080
      });
      
      expect(validPhoto.uri.length).assertLarger(0);
      expect(validPhoto.displayName.length).assertLarger(0);
      expect(validPhoto.dateModified).assertLarger(0);
      expect(validPhoto.size).assertLargerOrEqual(0);
      expect(validPhoto.width).assertLargerOrEqual(0);
      expect(validPhoto.height).assertLargerOrEqual(0);
    });
    
    /**
     * 测试照片格式支持
     */
    it('should support different image formats', () => {
      const formats = [
        { name: 'JPEG', mimeType: 'image/jpeg', extension: '.jpg' },
        { name: 'PNG', mimeType: 'image/png', extension: '.png' },
        { name: 'WEBP', mimeType: 'image/webp', extension: '.webp' },
        { name: 'HEIF', mimeType: 'image/heif', extension: '.heic' }
      ];
      
      formats.forEach(format => {
        const photo = createPhotoModel({
          uri: `content://media/photo/test${format.extension}`,
          displayName: `test${format.extension}`,
          dateModified: Date.now(),
          mimeType: format.mimeType
        });
        
        expect(photo.mimeType).assertEqual(format.mimeType);
        expect(photo.displayName.endsWith(format.extension)).assertTrue();
      });
    });
  });
}