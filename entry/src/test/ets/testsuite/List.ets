import PermissionServiceTest from '../services/PermissionService.test';
import PhotoServiceTest from '../services/PhotoService.test';
import GestureUtilsTest from '../utils/GestureUtils.test';
import ImageOptimizerTest from '../utils/ImageOptimizer.test';
import PhotoModelTest from '../models/PhotoModel.test';
import AppIntegrationTest from '../integration/AppIntegration.test';

/**
 * 测试套件列表
 * 包含所有要运行的测试用例
 */
export default function testsuite(): void {
  // 服务层测试
  PermissionServiceTest();
  PhotoServiceTest();
  
  // 工具类测试
  GestureUtilsTest();
  ImageOptimizerTest();
  
  // 模型测试
  PhotoModelTest();
  
  // 集成测试
  AppIntegrationTest();
}