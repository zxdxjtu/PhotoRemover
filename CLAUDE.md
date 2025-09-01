# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview
This is a HarmonyOS application project named "PhotoRemover" built using ArkTS (extended TypeScript for HarmonyOS). The project uses the Hvigor build system and follows the standard HarmonyOS application structure.

## Common Development Commands

### Build Commands
```bash
# Build the entire project
hvigor assembleHap

# Build in debug mode
hvigor assembleHap --mode debug

# Build in release mode  
hvigor assembleHap --mode release

# Clean build artifacts
hvigor clean
```

### Testing Commands
```bash
# Run unit tests
hvigor test

# Run tests for specific module
hvigor :entry:test
```

### Development Server
```bash
# Start development with hot reload (if configured)
hvigor --watch
```

## Project Architecture

### Directory Structure
- `AppScope/` - Application-level configuration and resources
- `entry/` - Main application module containing:
  - `src/main/ets/` - Main application source code in ArkTS
    - `entryability/` - Application abilities (lifecycle management)
    - `pages/` - UI pages and components
  - `src/main/resources/` - Application resources (strings, images, etc.)
  - `src/ohosTest/` - Integration tests
  - `src/test/` - Unit tests
- `hvigor/` - Build system configuration
- `oh_modules/` - Dependencies (similar to node_modules)

### Key Architecture Components

#### Abilities
- `EntryAbility.ets` - Main application ability that manages the application lifecycle
- `EntryBackupAbility.ets` - Handles application backup functionality
- Abilities are the entry points for HarmonyOS applications and handle system interactions

#### Pages and Components  
- `Index.ets` - Main page component using ArkTS declarative UI syntax
- Pages use the `@Entry` and `@Component` decorators
- UI built with ArkUI components like `RelativeContainer`, `Text`
- State management using `@State` decorator

#### Resources
- Organized in `base/`, `dark/` theme folders
- `element/` contains JSON definitions for colors, strings, floats
- `media/` contains images and icons
- `profile/` contains configuration files

### Configuration Files
- `build-profile.json5` - Build configuration with signing, products, and modules
- `module.json5` - Module manifest defining abilities, permissions, and metadata  
- `oh-package.json5` - Project dependencies and metadata
- `hvigorfile.ts` - Build script configuration
- `hvigor-config.json5` - Hvigor build system settings

### Testing Framework
- Uses `@ohos/hypium` testing framework
- Test files use `.test.ets` extension
- Standard test structure with `describe`, `it`, `expect` functions
- Integration tests in `ohosTest/`, unit tests in `test/`

### Development Notes
- Language: ArkTS (TypeScript extended for HarmonyOS)
- UI Framework: ArkUI with declarative syntax
- Build System: Hvigor (based on Node.js)
- Target SDK: HarmonyOS 5.0.5(17), Compatible: 5.0.1(13)
- Device Types: phone, tablet, 2in1

### Key Development Patterns
- Use `@State` for reactive state management in components
- Follow ArkUI component composition patterns
- Implement abilities for different application functionalities
- Organize resources by theme (base/dark) and type (element/media/profile)
- Use JSON5 format for configuration files

## HarmonyOS Permission Configuration Guide

### Error 9568289: Grant Request Permissions Failed

This error occurs during app installation when permission configuration is incorrect.

### Key Solutions

#### 1. Remove Unnecessary Permissions
Only request permissions that are actually needed. Remove `ohos.permission.INTERNET` if not required for core functionality.

#### 2. Correct Permission Declaration Format
Use this exact format in `module.json5`:
```json5
"requestPermissions": [
  {
    "name": "ohos.permission.READ_IMAGEVIDEO",
    "reason": "$string:permission_read_media_reason",
    "usedScene": {
      "abilities": ["EntryAbility"],
      "when": "inuse"
    }
  },
  {
    "name": "ohos.permission.WRITE_IMAGEVIDEO",
    "reason": "$string:permission_write_media_reason", 
    "usedScene": {
      "abilities": ["EntryAbility"],
      "when": "inuse"
    }
  }
]
```

#### 3. Ensure String Resources Exist
All permission reasons must have corresponding entries in `string.json`:
```json
{
  "name": "permission_read_media_reason",
  "value": "需要访问您的照片以进行快速筛选删除"
},
{
  "name": "permission_write_media_reason",
  "value": "需要删除选中的照片以释放存储空间"
}
```

#### 4. Signing Configuration
If error persists, configure signing in DevEco Studio:
- File → Project Structure → Signing Configs
- Enable "Support HarmonyOS" and "Automatically generate signing"

#### 5. Clean Build Process
After permission changes:
1. Clean build artifacts (if hvigor available in PATH)
2. Rebuild project completely
3. Reinstall on device

### Best Practices for Permission Management

1. **Minimal Permission Principle**: Only request permissions absolutely necessary
2. **Clear Reason Messages**: Provide user-friendly explanations in native language
3. **Runtime Permission Handling**: Check and request permissions when needed, not at startup
4. **Proper Error Handling**: Handle permission denials gracefully
5. **User Guidance**: Guide users to system settings if permission permanently denied

### Troubleshooting Checklist

- [ ] Remove unnecessary permissions (especially INTERNET if not needed)
- [ ] Verify permission names are correct (ohos.permission.*)
- [ ] Check reason strings exist in resources
- [ ] Ensure usedScene format is correct
- [ ] Configure app signing if needed
- [ ] Clean and rebuild project
- [ ] Check DevEco Studio project configuration

### Important Notes
- User_grant permissions require explicit user approval at runtime
- System_grant permissions are automatically granted if properly declared
- Media permissions (READ_IMAGEVIDEO, WRITE_IMAGEVIDEO) are user_grant type
- Permission configuration errors prevent app installation entirely

### Signing Configuration for Error 9568289

#### Configure Automatic Signing in DevEco Studio
1. **Method 1**: File → Project Structure → Signing Configs
   - Check "Support HarmonyOS" and "Automatically generate signing"
   - Wait for automatic signing to complete, then click OK

#### Manual Signing Configuration (Alternative)
If automatic signing fails, configure basic signing structure in `build-profile.json5`:

```json5
"signingConfigs": [
  {
    "name": "default", 
    "type": "HarmonyOS",
    "material": {
      "certpath": "",
      "storePassword": "",
      "keyAlias": "",
      "keyPassword": "",
      "profile": "",
      "signAlg": "SHA256withECDSA",
      "verify": true,
      "compatibleVersion": 5
    }
  }
]
```

#### Error 9568289 Solutions Summary
1. **Root Cause**: Media permissions (READ_IMAGEVIDEO, WRITE_IMAGEVIDEO) require ACL configuration
2. **Optimal Solution**: Use PhotoPicker mode - no direct permissions needed
3. **Permission Configuration**: Remove all media permissions from module.json5
4. **Signing Required**: Configure automatic signing in DevEco Studio for deployment
5. **App Architecture**: PhotoService defaults to PhotoPicker mode to avoid permission complexity

#### Final Working Configuration
```json5
// module.json5
"requestPermissions": []  // No direct media permissions needed

// PhotoService.ets
private usePickerMode: boolean = true; // Always use PhotoPicker mode
```

#### PhotoPicker Mode Benefits
- ✅ No complex ACL permission configuration needed
- ✅ Better user experience with system native picker
- ✅ Follows HarmonyOS security best practices
- ✅ Works on both emulator and real devices
- ✅ Automatic permission handling by system

# important-instruction-reminders
Do what has been asked; nothing more, nothing less.
NEVER create files unless they're absolutely necessary for achieving your goal.
ALWAYS prefer editing an existing file to creating a new one.
NEVER proactively create documentation files (*.md) or README files. Only create documentation files if explicitly requested by the User.