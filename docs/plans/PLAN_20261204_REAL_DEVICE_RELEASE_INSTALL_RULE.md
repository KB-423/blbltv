---
name: PLAN_20261204_REAL_DEVICE_RELEASE_INSTALL_RULE
description: 将真机调试完成后必须构建并安装 Release 版本固化为仓库级强制交付规则。
---

# 真机调试 Release 安装规则归档

## 修改内容

1. 在 `AGENTS.md` 新增第 6.8 节“真机调试后的 Release 安装规则”。
2. 明确检测到真实 Android 设备时，Debug 验证完成后必须继续构建并安装 Release 版本。
3. 增加 `flutter devices`、`flutter build apk --release`、`flutter install --release -d <device-id>` 的标准执行顺序。
4. 要求安装 Release 后验证首屏、主导航或本次改动路径。
5. 明确签名或升级冲突必须报告，严禁用 Debug APK 冒充 Release，严禁擅自卸载可能清除数据的旧版本。
6. 在 Agent 最终自检清单中增加“真机 Release 安装”检查项。

## 修改原因

此前真机验证主要停留在 Flutter Debug 会话，可能导致 Debug 正常但 Release 构建、混淆、签名或安装流程未被验证。
将 Release 安装纳入强制交付流程，可以确保最终设备上运行的是可交付构建，而不是临时调试包。
