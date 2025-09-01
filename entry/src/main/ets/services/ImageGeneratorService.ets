import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { image } from '@kit.ImageKit';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@ohos.base';
import { fileIo } from '@kit.CoreFileKit';
import { dataSharePredicates } from '@kit.ArkData';
import fs from '@ohos.file.fs';

// 定义颜色信息接口
interface ColorInfo {
  name: string;
  rgb: number[];
}

// 定义结果接口
interface GenerateResult {
  success: boolean;
  message: string;
  count: number;
}

/**
 * 图片生成和存储服务
 * 用于创建真实的彩色测试图片并保存到系统图库
 */
export class ImageGeneratorService {
  private static instance: ImageGeneratorService;
  private phAccessHelper: photoAccessHelper.PhotoAccessHelper | null = null;
  private context: common.UIAbilityContext | null = null;

  private constructor() {}

  static getInstance(): ImageGeneratorService {
    if (!ImageGeneratorService.instance) {
      ImageGeneratorService.instance = new ImageGeneratorService();
    }
    return ImageGeneratorService.instance;
  }

  /**
   * 初始化服务
   */
  async initialize(context: common.UIAbilityContext): Promise<void> {
    try {
      this.context = context;
      this.phAccessHelper = photoAccessHelper.getPhotoAccessHelper(context);
      console.info('ImageGeneratorService 初始化成功');
    } catch (error) {
      const err = error as BusinessError;
      console.error('ImageGeneratorService 初始化失败:', JSON.stringify(err));
      throw new Error('ImageGeneratorService 初始化失败: ' + (err.message || '未知错误'));
    }
  }

  /**
   * 生成彩色测试图片并保存到图库
   */
  async generateAndSaveTestPhotos(): Promise<GenerateResult> {
    if (!this.phAccessHelper || !this.context) {
      const result: GenerateResult = {
        success: false,
        message: '服务未初始化',
        count: 0
      };
      return result;
    }

    try {
      console.info('开始生成真实测试照片到图库...');

      const colors: ColorInfo[] = [
        { name: '红色', rgb: [255, 100, 100] },
        { name: '蓝色', rgb: [100, 150, 255] },
        { name: '绿色', rgb: [100, 255, 150] },
        { name: '黄色', rgb: [255, 255, 100] },
        { name: '紫色', rgb: [200, 100, 255] },
        { name: '橙色', rgb: [255, 165, 0] },
        { name: '青色', rgb: [100, 255, 255] },
        { name: '粉色', rgb: [255, 192, 203] },
        { name: '棕色', rgb: [139, 69, 19] },
        { name: '灰色', rgb: [128, 128, 128] }
      ];

      let savedCount = 0;

      for (let i = 0; i < colors.length; i++) {
        try {
          const color = colors[i];
          const imageName = `测试照片_${color.name}_${(i + 1).toString().padStart(2, '0')}.jpg`;
          
          console.info(`正在生成: ${imageName}`);
          
          // 创建真实的图片并保存到图库
          const success = await this.createAndSaveColorImage(color.rgb, imageName);
          if (success) {
            savedCount++;
            console.info(`✅ 成功生成并保存: ${imageName}`);
          } else {
            console.error(`❌ 生成失败: ${imageName}`);
          }
        } catch (error) {
          console.error(`生成照片失败 ${i + 1}:`, JSON.stringify(error));
        }
      }

      const result: GenerateResult = {
        success: savedCount > 0,
        message: `成功生成 ${savedCount}/${colors.length} 张真实测试照片到图库`,
        count: savedCount
      };
      return result;

    } catch (error) {
      const err = error as BusinessError;
      console.error('生成测试照片过程出错:', JSON.stringify(err));
      const result: GenerateResult = {
        success: false,
        message: '生成测试照片失败: ' + (err.message || '未知错误'),
        count: 0
      };
      return result;
    }
  }

  /**
   * 创建彩色图片并保存到系统图库
   */
  private async createAndSaveColorImage(rgb: number[], fileName: string): Promise<boolean> {
    try {
      // Step 1: 创建像素数据
      const width = 800;
      const height = 600;
      const pixelBytesSize = width * height * 4; // RGBA
      
      // 创建像素数组
      const pixelData = new Uint8Array(pixelBytesSize);
      
      // 填充纯色背景
      for (let i = 0; i < pixelBytesSize; i += 4) {
        pixelData[i] = rgb[0];     // Red
        pixelData[i + 1] = rgb[1]; // Green  
        pixelData[i + 2] = rgb[2]; // Blue
        pixelData[i + 3] = 255;    // Alpha (完全不透明)
      }

      // 在中心区域添加白色文字背景
      const centerX = Math.floor(width / 2);
      const centerY = Math.floor(height / 2);
      const textAreaWidth = 200;
      const textAreaHeight = 60;

      for (let y = centerY - textAreaHeight / 2; y < centerY + textAreaHeight / 2; y++) {
        for (let x = centerX - textAreaWidth / 2; x < centerX + textAreaWidth / 2; x++) {
          if (x >= 0 && x < width && y >= 0 && y < height) {
            const index = (y * width + x) * 4;
            // 白色背景
            pixelData[index] = 255;
            pixelData[index + 1] = 255;
            pixelData[index + 2] = 255;
            pixelData[index + 3] = 255;
          }
        }
      }

      // Step 2: 创建PixelMap
      const imageInfo: image.ImageInfo = {
        size: { height: height, width: width },
        pixelFormat: image.PixelMapFormat.RGBA_8888,
        density: 160,
        stride: width * 4,
        alphaType: image.AlphaType.OPAQUE,
        mimeType: 'image/jpeg',
        isHdr: false
      };

      const pixelMap = await image.createPixelMap(pixelData.buffer, imageInfo);
      
      // Step 3: 转换为JPEG格式
      const packOpts: image.PackingOption = {
        format: "image/jpeg",
        quality: 95
      };

      const imagePackerApi = image.createImagePacker();
      const jpegArrayBuffer: ArrayBuffer = await imagePackerApi.packing(pixelMap, packOpts);
      
      // 释放资源
      await imagePackerApi.release();
      await pixelMap.release();

      // Step 4: 保存到系统图库
      const saveSuccess = await this.saveToGallery(jpegArrayBuffer, fileName);
      
      return saveSuccess;

    } catch (error) {
      console.error(`创建图片失败 ${fileName}:`, JSON.stringify(error));
      return false;
    }
  }

  /**
   * 将图片数据保存到系统图库
   */
  private async saveToGallery(imageData: ArrayBuffer, fileName: string): Promise<boolean> {
    if (!this.phAccessHelper || !this.context) {
      console.error('PhotoAccessHelper或Context未初始化');
      return false;
    }

    try {
      // Step 1: 创建图片资产
      const createOptions: photoAccessHelper.CreateOptions = {
        title: fileName.replace('.jpg', '') // 移除扩展名
      };

      const photoUri: string = await this.phAccessHelper.createAsset(
        photoAccessHelper.PhotoType.IMAGE, 
        'jpg', 
        createOptions
      );

      // Step 2: 写入图片数据
      const file: fs.File = await fs.open(photoUri, fs.OpenMode.WRITE_ONLY | fs.OpenMode.CREATE);
      
      // 使用fs写入数据
      const writeBytes: number = await fs.write(file.fd, imageData);
      console.info(`写入了 ${writeBytes} 字节到 ${fileName}`);
      
      // Step 3: 关闭文件
      await fs.close(file.fd);
      
      console.info(`✅ 图片已成功保存到图库: ${fileName}`);
      return true;

    } catch (error) {
      const err = error as BusinessError;
      console.error(`保存到图库失败 ${fileName}:`, err.code, err.message);
      return false;
    }
  }

  /**
   * 检查是否已有测试照片
   */
  async hasTestPhotos(): Promise<boolean> {
    if (!this.phAccessHelper) {
      return false;
    }

    try {
      const predicates = new dataSharePredicates.DataSharePredicates();
      const fetchOptions: photoAccessHelper.FetchOptions = {
        fetchColumns: [photoAccessHelper.PhotoKeys.DISPLAY_NAME.toString()],
        predicates: predicates
      };

      const fetchResult = await this.phAccessHelper.getAssets(fetchOptions);
      
      if (fetchResult.getCount() > 0) {
        const assets = await fetchResult.getAllObjects();
        const testPhotoCount = assets.filter(asset => 
          asset.displayName && asset.displayName.includes('测试照片_')
        ).length;
        
        await fetchResult.close();
        console.info(`检测到 ${testPhotoCount} 张现有测试照片`);
        return testPhotoCount >= 5;
      }

      return false;

    } catch (error) {
      console.error('检查测试照片失败:', JSON.stringify(error));
      return false;
    }
  }
}