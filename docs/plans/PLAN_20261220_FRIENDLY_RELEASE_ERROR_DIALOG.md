---
name: FRIENDLY_RELEASE_ERROR_DIALOG
description: 新增统一错误文案格式化器，Release 模式下将底层异常转换为用户友好的中文提示，Debug 模式下保持透传原始报错
---

# PLAN_20261220_FRIENDLY_RELEASE_ERROR_DIALOG

## 1. 修改了什么

1. **新增统一错误文案格式化器**（[tv_error_message_formatter.dart](../../lib/core/utils/tv_error_message_formatter.dart)）：
   - `kDebugMode`（Debug 模式）：原样透传原始报错文案，与现有行为完全一致，便于联调排障。
   - Release / Profile 模式：按鉴权登录、风控频控、网络/超时、版权/地区/预告片、内容下架、视频播放/解码、服务端与运行时技术异常分类转换为自然、简洁的中文标题、提示文案与图标，屏蔽 `DioException` / `SocketException` / `TypeError` / URL / 错误码等技术噪声；已整理好的简短中文业务提示直接保留。
2. **全站统一接入 `TvErrorView`**（[tv_status_view.dart](../../lib/widgets/tv_status_view.dart)）：
   - `TvErrorView` 通过 `TvErrorMessageFormatter.format(error)` 渲染图标、标题与提示文案，一次性覆盖全站 15 处错误弹窗/面板（推荐、热门、追番、影视、直播、频道、动态、搜索、历史/收藏/追番、三类播放器及启动页）。
3. **新增单元测试**（[tv_error_message_formatter_test.dart](../../test/tv_error_message_formatter_test.dart)）：
   - 验证 Debug 模式原样透传、Release 模式各类技术异常脱敏为友好提示以及干净中文业务文案保留。

## 2. 为什么修改

提升 Release 正式包大屏用户的异常提示体验，避免直接把英文堆栈和接口错误码暴露给电视用户，同时保持 Debug 开发调试的原始报错可见性。

## 3. 验证结果与遗留事项

- `flutter analyze`：0 issues。
- `flutter test`：253 / 253 全部通过（含新增 [tv_error_message_formatter_test.dart](../../test/tv_error_message_formatter_test.dart)）。
- `flutter build apk --release`：构建通过（59.3 MB）。
- 真机部署：已安装并拉起至 Android TV（`192.168.5.17:5555`）。
- 遗留事项：无。
