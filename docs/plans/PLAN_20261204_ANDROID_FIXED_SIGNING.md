---
name: android-fixed-signing
description: 为 Android 项目生成固定的 RSA 4096 位 JKS 签名，并让 Debug/Release 共用同一证书，避免换机器后签名变化。
---

# PLAN_20261204_ANDROID_FIXED_SIGNING

## 修改原因

当前 Release 构建直接复用 Android 默认 Debug 签名，而 Debug Key 通常位于每台机器的用户目录中。
换机器后会生成不同证书，导致 APK 无法覆盖安装或升级。

## 实施内容

1. 在 `android/keystore/` 生成固定 RSA 4096 位 JKS。
2. 使用随机密码文件，避免把密码写入 Gradle 或源码。
3. 在 `android/app/build.gradle.kts` 中创建固定 signingConfig。
4. Debug 与 Release 构建均绑定该 signingConfig。
5. 缺少 Keystore 或密码文件时直接报错，不产生不同签名的 APK。
6. 通过 `apksigner` 对比 Debug/Release 证书指纹。

## 边界

- 密钥与密码不提交 Git。
- 换机器需要安全复制 `android/keystore/`。
- 本任务不处理 Play Store 发布、密钥托管或 CI Secret 配置。

## 验证结果

1. 已生成 RSA 4096 位 JKS，Alias 为 `bili_tv_release`。
2. Debug 与 Release 均使用固定 signingConfig。
3. `apksigner` 校验 Debug/Release 证书 SHA-256 均为：
   `22:50:FE:4A:D2:B5:E2:FE:71:DD:A1:79:61:15:3E:30:91:E0:F7:F6:35:ED:F5:46:5B:D4:1D:BA:1E:50:A3:F2`。
4. `app-release.apk` 构建成功，大小约 56 MB。
5. Keystore 和密码文件均被 Git 忽略，未进入版本控制。
