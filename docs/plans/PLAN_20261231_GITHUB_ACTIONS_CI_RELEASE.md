---
name: github-actions-ci-release
description: 新增 GitHub Actions CI 构建验证与 Tag 自动打包发布 Release 产物工作流
---

# PLAN_20261231_GITHUB_ACTIONS_CI_RELEASE

## 1. 修改了什么

1. **新增 GitHub Actions 工作流** `.github/workflows/ci-release.yml`：
   - **`verify` 作业（提交与 PR 触发）**：在任意分支 `push`、指向 `main` 的 `pull_request`、`v*` Tag 推送及手动 `workflow_dispatch` 时运行；依次执行 `flutter pub get`、`flutter analyze`、`flutter test`、`flutter build apk --debug` 与 `flutter build apk --release`（Tag 推送时由 `release` 作业承担 Release 构建，避免重复）。
   - **CI 签名适配**：不改动 `android/app/build.gradle.kts` 固定签名契约；`verify` 优先解码 `ANDROID_KEYSTORE_BASE64` / `ANDROID_KEYSTORE_PASSWORD` Secrets，未配置时自动生成临时自签名 keystore（alias `bili_tv_release`）用于构建验证，并在 `if: always()` 中清理。
   - **`release` 作业（`v*` Tag 推送触发）**：依赖 `verify` 通过后运行，强制校验生产签名 Secrets，分别构建通用版 `bili_tv-<tag>-universal.apk` 与分 ABI 版 `bili_tv-<tag>-<abi>.apk`，生成 `SHA256SUMS.txt`，并通过 `softprops/action-gh-release@v2` 自动发布 GitHub Release（含自动 Release Notes 与 `-` 预发布 Tag 识别）。
   - **Runner 内存保护**：通过 `$HOME/.gradle/gradle.properties` 将 CI 环境 Gradle JVM 堆内存覆盖为 `-Xmx4G -XX:MaxMetaspaceSize=1G`，避免项目本地 `android/gradle.properties` 的 `-Xmx8G` 在 7GB Runner 上触发 OOM。

## 2. 为什么修改

- 为项目补齐自动化持续集成与发布流水线，在每次提交/PR 自动守门（静态分析、测试与 APK 构建），并在推送版本 Tag 时自动产出一套可直接安装到 Android TV / 电视盒子的已签名 Release APK 与校验文件。

## 3. 验证结果与遗留事项

- **YAML 语法与结构校验**：已通过本地脚本校验 `.github/workflows/ci-release.yml` 语法及关键字段。
- **遗留事项**：在仓库 `Settings -> Secrets and variables -> Actions` 配置 `ANDROID_KEYSTORE_BASE64` 与 `ANDROID_KEYSTORE_PASSWORD` 后，推送 `v*` Tag 即可自动完成签名发布。
