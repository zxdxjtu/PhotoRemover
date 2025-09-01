/**
 * 照片数据模型
 */
export interface PhotoModel {
  uri: string;                    // 照片URI
  displayName: string;            // 文件名
  dateModified: number;          // 修改时间戳
  size: number;                  // 文件大小（字节）
  width: number;                 // 图片宽度
  height: number;                // 图片高度
  mimeType: string;              // MIME类型
  status: PhotoStatus;           // 照片状态
}

/**
 * 照片状态枚举
 */
export enum PhotoStatus {
  UNPROCESSED = 'unprocessed',     // 未处理
  MARKED_DELETE = 'marked_delete', // 标记删除
  KEPT = 'kept',                   // 已保留
  DELETED = 'deleted'              // 已删除
}

/**
 * 照片操作结果
 */
export interface PhotoOperationResult {
  success: boolean;              // 操作是否成功
  message?: string;              // 结果消息
  affectedCount?: number;        // 影响的照片数量
}

/**
 * 照片数据接口（用于创建PhotoModel）
 */
export interface PhotoData {
  uri: string;
  displayName: string;
  dateModified: number;
  size: number;
  width: number;
  height: number;
  mimeType: string;
}

/**
 * 创建PhotoModel实例
 */
export function createPhotoModel(photoData: PhotoData): PhotoModel {
  return {
    uri: photoData.uri,
    displayName: photoData.displayName,
    dateModified: photoData.dateModified,
    size: photoData.size,
    width: photoData.width,
    height: photoData.height,
    mimeType: photoData.mimeType,
    status: PhotoStatus.UNPROCESSED
  };
}