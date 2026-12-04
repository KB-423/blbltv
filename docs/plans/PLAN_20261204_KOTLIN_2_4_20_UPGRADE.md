---
name: kotlin-2-4-20-upgrade
description: 升级 Android Kotlin Gradle Plugin 到 Flutter 当前最低要求，消除 Android 构建依赖版本告警并验证 APK 编译。
---

# PLAN_20261204_KOTLIN_2_4_20_UPGRADE

## 修改内容

1. 将 `android/settings.gradle.kts` 的 `org.jetbrains.kotlin.android` 插件版本从 `2.4.0` 升级到 `2.4.20`。
2. 保持 AGP `9.3.1`、Gradle `9.5.0`、Java/Kotlin JVM Target `17` 与现有 Flutter 配置不变。

## 修改原因

Flutter 3.50.1 在 Android 构建依赖校验中提示当前 KGP 版本即将失去支持，并明确要求升级到至少 `2.4.20`。
继续保留旧版本会让每次构建出现告警，并可能在后续 Flutter 版本中直接阻断编译。

## 验证目标

1. Gradle 能成功解析 Kotlin Android Plugin `2.4.20`。
2. Android Debug APK 完成 Kotlin 与 Java 编译。
3. 原 Kotlin 版本告警消失。

## 验证结果

- `assembleDebug` 成功，构建耗时约 86.8 秒。
- 产物：`build/app/outputs/flutter-apk/app-debug.apk`。
- Flutter 的 Kotlin 最低版本校验未再输出 `2.4.10` 告警。
- AGP `9.3.1`、Gradle `9.5.0` 与 JVM Target `17` 组合保持不变。
