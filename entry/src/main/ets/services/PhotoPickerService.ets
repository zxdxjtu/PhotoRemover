import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { BusinessError } from '@ohos.base';
import { PhotoModel, PhotoData, createPhotoModel } from '../models/PhotoModel';

export interface PickerResult {
  success: boolean;
  photos: PhotoModel[];
  message: string;
}

interface DeleteSimulationResult {
  success: boolean;
  message: string;
}

/**
 * 照片选择器服务
 * 使用系统PhotoPicker避开权限问题
 */
export class PhotoPickerService {
  private static instance: PhotoPickerService;
  
  private constructor() {}
  
  static getInstance(): PhotoPickerService {
    if (!PhotoPickerService.instance) {
      PhotoPickerService.instance = new PhotoPickerService();
    }
    return PhotoPickerService.instance;
  }

  /**
   * 使用PhotoPicker选择照片
   */
  async pickPhotos(maxSelectNumber: number = 300): Promise<PickerResult> {
    try {
      console.info(`开始使用PhotoPicker选择照片，最多${maxSelectNumber}张`);
      
      const photoSelectOptions = new photoAccessHelper.PhotoSelectOptions();
      photoSelectOptions.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      photoSelectOptions.maxSelectNumber = maxSelectNumber;
      
      const photoPicker = new photoAccessHelper.PhotoViewPicker();
      const photoSelectResult = await photoPicker.select(photoSelectOptions);
      
      if (!photoSelectResult || !photoSelectResult.photoUris || photoSelectResult.photoUris.length === 0) {
        return {
          success: false,
          photos: [],
          message: '未选择任何照片'
        };
      }
      
      // 将选择的照片URI转换为PhotoModel
      const photos: PhotoModel[] = [];
      for (let i = 0; i < photoSelectResult.photoUris.length; i++) {
        const uri = photoSelectResult.photoUris[i];
        const photoData: PhotoData = {
          uri: uri,
          displayName: `选中照片_${i + 1}.jpg`,
          dateModified: Date.now(),
          size: 0, // PhotoPicker无法直接获取文件大小
          width: 1920,
          height: 1080,
          mimeType: 'image/jpeg'
        };
        
        const photo = createPhotoModel(photoData);
        photos.push(photo);
      }
      
      console.info(`PhotoPicker成功选择了${photos.length}张照片`);
      
      return {
        success: true,
        photos: photos,
        message: `成功选择${photos.length}张照片`
      };
      
    } catch (error) {
      const err = error as BusinessError;
      console.error('PhotoPicker选择照片失败:', JSON.stringify(err));
      
      return {
        success: false,
        photos: [],
        message: '选择照片失败: ' + (err.message || '未知错误')
      };
    }
  }

  /**
   * 使用PhotoPicker选择单张照片
   */
  async pickSinglePhoto(): Promise<PickerResult> {
    return this.pickPhotos(1);
  }

  /**
   * 删除操作说明（HarmonyOS普通应用无法直接删除系统照片）
   */
  async simulateDelete(uris: string[]): Promise<DeleteSimulationResult> {
    console.info(`无法自动删除${uris.length}张照片，需要用户手动删除`);
    
    // 等待一下让用户看到信息
    await new Promise<void>((resolve) => {
      setTimeout(() => resolve(), 300);
    });
    
    const result: DeleteSimulationResult = {
      success: false, // 返回false表示需要用户手动处理
      message: `由于HarmonyOS系统安全限制，需要您手动删除这${uris.length}张照片。\n\n请打开系统相册，找到这些照片并删除它们。`
    };
    
    return result;
  }
}