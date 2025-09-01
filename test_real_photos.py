#!/usr/bin/env python3
"""
PhotoRemover 真实照片测试脚本
生成测试照片并验证应用功能
"""

import os
import subprocess
import time
from PIL import Image, ImageDraw, ImageFont
import random

def create_test_photos():
    """生成测试照片到Pictures目录"""
    print("🎨 开始生成测试照片...")
    
    # 创建目录
    pictures_dir = os.path.expanduser("~/Pictures/PhotoRemoverTest")
    os.makedirs(pictures_dir, exist_ok=True)
    
    colors = [
        (255, 99, 132),   # 红色
        (54, 162, 235),   # 蓝色
        (255, 205, 86),   # 黄色
        (75, 192, 192),   # 青色
        (153, 102, 255),  # 紫色
        (255, 159, 64),   # 橙色
        (199, 199, 199),  # 灰色
        (83, 102, 255),   # 靛蓝色
        (255, 99, 255),   # 品红色
        (99, 255, 132),   # 绿色
    ]
    
    for i in range(1, 11):
        color = colors[i-1]
        
        # 创建图像
        img = Image.new('RGB', (1920, 1080), color)
        draw = ImageDraw.Draw(img)
        
        # 添加文字
        try:
            # 尝试使用系统中文字体
            font = ImageFont.truetype('/System/Library/Fonts/PingFang.ttc', 120)
        except:
            try:
                font = ImageFont.truetype('/System/Library/Fonts/Arial.ttf', 120)
            except:
                font = ImageFont.load_default()
        
        text = f'测试照片 {i}'
        
        # 计算文字位置（居中）
        bbox = draw.textbbox((0, 0), text, font=font)
        text_width = bbox[2] - bbox[0]
        text_height = bbox[3] - bbox[1]
        x = (1920 - text_width) // 2
        y = (1080 - text_height) // 2
        
        # 绘制文字（白色文字 + 黑色边框以提高可读性）
        # 黑色边框
        for dx in [-2, -1, 0, 1, 2]:
            for dy in [-2, -1, 0, 1, 2]:
                if dx != 0 or dy != 0:
                    draw.text((x + dx, y + dy), text, fill='black', font=font)
        
        # 白色文字
        draw.text((x, y), text, fill='white', font=font)
        
        # 保存图片
        filename = os.path.join(pictures_dir, f'test_photo_{i:02d}.jpg')
        img.save(filename, 'JPEG', quality=90)
        
        print(f"✅ 生成照片 {i:02d}: {filename} (颜色: RGB{color})")
    
    print(f"📸 完成！生成了10张测试照片到: {pictures_dir}")
    return pictures_dir

def show_test_photos(pictures_dir):
    """显示生成的测试照片信息"""
    print("\n📋 测试照片清单:")
    files = sorted([f for f in os.listdir(pictures_dir) if f.endswith('.jpg')])
    
    for i, filename in enumerate(files, 1):
        filepath = os.path.join(pictures_dir, filename)
        size = os.path.getsize(filepath)
        print(f"  {i:2d}. {filename} ({size//1024:.1f} KB)")
    
    return len(files)

def copy_photos_to_simulator():
    """将测试照片复制到HarmonyOS模拟器可访问的位置"""
    print("\n📱 尝试将照片复制到模拟器...")
    
    # 这里需要根据实际的HarmonyOS模拟器照片目录进行调整
    # 通常模拟器的照片目录可能在以下位置之一：
    simulator_paths = [
        "~/Pictures/",  # macOS系统照片目录
        "~/Desktop/HarmonyOS_Photos/",  # 自定义目录
    ]
    
    source_dir = os.path.expanduser("~/Pictures/PhotoRemoverTest")
    
    for sim_path in simulator_paths:
        try:
            sim_path_expanded = os.path.expanduser(sim_path)
            if os.path.exists(sim_path_expanded):
                print(f"📂 将照片复制到: {sim_path_expanded}")
                subprocess.run([
                    'cp', '-r', source_dir, 
                    os.path.join(sim_path_expanded, 'PhotoRemoverTest')
                ], check=True)
                print("✅ 复制完成")
                return True
        except Exception as e:
            print(f"⚠️  复制到 {sim_path} 失败: {e}")
    
    print("ℹ️  请手动将照片导入到HarmonyOS模拟器的图库中")
    return False

def verify_build():
    """验证应用编译状态"""
    print("\n🔨 检查应用编译状态...")
    
    try:
        # 检查项目目录
        project_dir = "/Users/a1/DevEcoStudioProjects/PhotoRemover"
        if not os.path.exists(project_dir):
            print("❌ 项目目录不存在")
            return False
        
        # 检查关键文件
        key_files = [
            "entry/src/main/ets/services/PhotoService.ets",
            "entry/src/main/ets/services/PermissionService.ets", 
            "entry/src/main/module.json5"
        ]
        
        for file in key_files:
            filepath = os.path.join(project_dir, file)
            if os.path.exists(filepath):
                print(f"✅ {file}")
            else:
                print(f"❌ {file} 不存在")
                return False
        
        print("✅ 应用代码文件完整")
        return True
        
    except Exception as e:
        print(f"❌ 检查失败: {e}")
        return False

def show_test_instructions():
    """显示测试说明"""
    print("\n" + "="*60)
    print("📱 PhotoRemover 应用测试指南")
    print("="*60)
    
    print("\n🔧 测试环境准备:")
    print("1. ✅ 已生成10张真实测试照片")
    print("2. ✅ 已恢复PhotoService真实照片访问功能")
    print("3. ✅ 已恢复PermissionService真实权限检查")
    print("4. ✅ 已更新权限配置为READ/WRITE_IMAGEVIDEO")
    
    print("\n📋 测试步骤:")
    print("1. 在DevEco Studio中打开项目")
    print("2. 将生成的测试照片导入到模拟器图库")
    print("3. 构建并运行应用到HarmonyOS模拟器")
    print("4. 授权照片访问权限")
    print("5. 验证照片加载和显示")
    print("6. 测试左滑删除、上滑保留手势")
    print("7. 确认删除功能正常工作")
    
    print("\n🧪 预期测试结果:")
    print("- 应用启动后显示真实照片（不是mock数据）")
    print("- 左滑手势能够标记照片为删除状态")
    print("- 上滑手势能够标记照片为保留状态")
    print("- 点击删除按钮后照片被真实删除")
    print("- 应用状态实时更新，已删除照片不再显示")
    
    print("\n⚠️  注意事项:")
    print("- 测试照片存储在: ~/Pictures/PhotoRemoverTest/")
    print("- 请确保模拟器已配置照片访问权限")
    print("- 如果权限被拒绝，请检查ACL配置")
    print("- 删除操作不可逆，请使用测试照片")
    
    print("\n🔍 故障排除:")
    print("- 如果看到mock照片说明代码未更新")
    print("- 如果权限被拒绝，参考 /docs/permission-fix-solution.md")
    print("- 如果删除无反应，检查PhotoService.deleteAssets调用")
    
    print("\n" + "="*60)

def main():
    """主函数"""
    print("🚀 PhotoRemover 真实照片测试准备")
    print("=" * 50)
    
    # 生成测试照片
    pictures_dir = create_test_photos()
    
    # 显示照片信息
    photo_count = show_test_photos(pictures_dir)
    
    # 尝试复制到模拟器
    copy_photos_to_simulator()
    
    # 验证构建状态
    build_ok = verify_build()
    
    # 显示测试指南
    show_test_instructions()
    
    if build_ok and photo_count == 10:
        print("\n✅ 测试环境准备完成！")
        print("📱 现在可以在DevEco Studio中运行应用进行测试")
    else:
        print("\n❌ 测试环境准备未完成，请检查上述问题")
    
    return build_ok and photo_count == 10

if __name__ == "__main__":
    success = main()
    exit(0 if success else 1)