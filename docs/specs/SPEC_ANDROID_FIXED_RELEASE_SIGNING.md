# SPEC-020: Android 固定签名与跨机器一致构建

> **文档标识**：`SPEC-020-ANDROID-FIXED-RELEASE-SIGNING`
> **状态**：已完成并通过 Debug/Release 证书一致性校验
> **目标模块**：Android Gradle signingConfig、项目专属 JKS、签名备份说明
> **使用边界**：仅用于本项目个人技术研究与侧载安装

---

## 1. 业务目标

为 Bili for TV 生成一套固定的 Android 应用签名，使同一应用在不同机器、不同构建时间编译出的
Debug 与 Release APK 使用完全相同的证书指纹，从而支持原位覆盖安装和版本升级。

## 2. 签名契约

1. 使用 RSA 4096 位密钥，证书有效期不少于 25 年。
2. 固定 Key Alias 为 `bili_tv_release`。
3. Debug 与 Release 构建类型均使用同一套固定签名。
4. Release 密钥缺失时构建必须失败，禁止静默回退到机器随机 Debug Key。
5. 签名密码不得写入构建脚本、日志或提交到 Git。

## 3. 文件边界

- Keystore：`android/keystore/bili_tv-release.jks`
- 本地密码文件：`android/keystore/.password`
- 两个文件由 `.gitignore` 排除。
- 换机器时必须通过安全渠道复制整个 `android/keystore/` 目录，并在构建前恢复文件权限。

## 4. 验收

- [x] 生成证书并输出 SHA-256 指纹。
- [x] Gradle Debug 与 Release 均引用固定 signingConfig。
- [x] 缺少密钥时不会生成使用其他证书的 APK。
- [x] Debug 与 Release APK 的签名证书 SHA-256 完全一致。
- [x] Release APK 构建与签名校验通过。

## 5. 生成结果

- Alias：`bili_tv_release`
- Key：RSA 4096-bit
- 签名算法：SHA384withRSA
- 有效期：2026-12-04 至 2054-04-21
- SHA-256：`22:50:FE:4A:D2:B5:E2:FE:71:DD:A1:79:61:15:3E:30:91:E0:F7:F6:35:ED:F5:46:5B:D4:1D:BA:1E:50:A3:F2`
- SHA-1：`82:C5:5D:F3:50:F8:DB:D8:97:C8:42:FF:96:A6:6D:AE:0F:58:B8:35`
- Debug APK 与 Release APK 均通过 `apksigner verify --print-certs`，证书指纹一致。

## 6. 跨机器恢复

换机器时安全复制以下两个文件，并保持目录权限为 `700`、文件权限为 `600`：

- `android/keystore/bili_tv-release.jks`
- `android/keystore/.password`

丢失 Keystore 后将无法恢复同一签名，只能重新生成证书。
