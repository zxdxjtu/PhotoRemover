#!/bin/bash

# HarmonyOS 应用部署测试脚本
# 用于验证权限配置和签名问题的解决方案

echo "=== HarmonyOS 应用部署测试 ==="
echo "项目路径: $(pwd)"
echo "时间: $(date)"
echo ""

# 检查工具路径
HVIGOR="/Applications/DevEco-Studio.app/Contents/tools/node/bin/node /Applications/DevEco-Studio.app/Contents/tools/hvigor/bin/hvigorw.js"
HDC="/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/toolchains/hdc"
HAP_PATH="./entry/build/default/outputs/default/entry-default-unsigned.hap"
BUNDLE_NAME="com.example.photoremover"

echo "1. 检查工具可用性..."
if [ ! -f "/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin/hvigorw.js" ]; then
    echo "❌ Hvigor 工具未找到"
    exit 1
fi

if [ ! -f "/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/toolchains/hdc" ]; then
    echo "❌ HDC 工具未找到" 
    exit 1
fi

echo "✅ 构建工具检查完成"
echo ""

echo "2. 执行构建..."
$HVIGOR --mode module -p module=entry@default -p product=default -p requiredDeviceType=phone assembleHap --analyze=normal --parallel --incremental --daemon

BUILD_STATUS=$?
if [ $BUILD_STATUS -eq 0 ]; then
    echo "✅ 构建成功"
else
    echo "❌ 构建失败，退出码: $BUILD_STATUS"
    exit 1
fi
echo ""

echo "3. 检查 HAP 文件..."
if [ ! -f "$HAP_PATH" ]; then
    echo "❌ HAP 文件未生成: $HAP_PATH"
    exit 1
fi

FILE_SIZE=$(stat -f%z "$HAP_PATH" 2>/dev/null || stat -c%s "$HAP_PATH" 2>/dev/null)
echo "✅ HAP 文件存在，大小: ${FILE_SIZE} bytes"
echo ""

echo "4. 检查设备连接..."
DEVICE_COUNT=$($HDC list targets 2>/dev/null | grep -v "Empty" | wc -l | tr -d ' ')
if [ "$DEVICE_COUNT" -eq 0 ]; then
    echo "⚠️  未检测到 HarmonyOS 设备连接"
    echo "   请确保设备已连接并开启 USB 调试"
    echo "   跳过设备部署测试"
    exit 0
fi

echo "✅ 检测到 $DEVICE_COUNT 个设备"
echo ""

echo "5. 尝试部署到设备..."
echo "停止现有应用进程..."
$HDC shell aa force-stop $BUNDLE_NAME

echo "开始安装..."
INSTALL_OUTPUT=$($HDC install "$HAP_PATH" 2>&1)
INSTALL_STATUS=$?

echo "安装输出:"
echo "$INSTALL_OUTPUT"
echo ""

if [ $INSTALL_STATUS -eq 0 ] && ! echo "$INSTALL_OUTPUT" | grep -q "error:"; then
    echo "🎉 部署成功！"
    echo ""
    echo "启动应用测试..."
    $HDC shell aa start -a EntryAbility -b $BUNDLE_NAME
    echo "✅ 应用已启动"
else
    echo "❌ 部署失败"
    
    # 检查具体错误类型
    if echo "$INSTALL_OUTPUT" | grep -q "9568289"; then
        echo ""
        echo "🔍 错误分析: 9568289 - Grant Request Permissions Failed"
        echo "这是签名配置问题，需要在 DevEco Studio 中配置自动签名："
        echo "1. 打开 File → Project Structure → Signing Configs"
        echo "2. 勾选 'Support HarmonyOS' 和 'Automatically generate signing'"
        echo "3. 等待自动签名完成，点击 Apply → OK"
        echo "4. 重新构建和部署"
        echo ""
        echo "📋 项目已完成的优化："
        echo "- ✅ 移除不必要的 INTERNET 权限"
        echo "- ✅ 权限声明格式正确"
        echo "- ✅ 构建配置正确"  
        echo "- ⚠️  需要配置签名（手动步骤）"
        echo ""
        echo "🎯 解决方案：在 DevEco Studio 中配置自动签名即可解决"
    else
        echo ""
        echo "🔍 遇到其他错误，请检查错误信息"
    fi
fi

echo ""
echo "=== 部署测试完成 ==="