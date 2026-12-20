---
name: FIX_4K_QUALITY_480P_FALLBACK
description: 修复清晰度设置为 4K (120) 时，在无 4K 轨的视频上错误回退选中 480P (32) 的问题
---

# PLAN_20261220_FIX_4K_QUALITY_480P_FALLBACK

## 1. 修改了什么

1. **先锁定目标清晰度层级，再在该清晰度内部做编解码器优选**（[player_repository.dart](../../lib/features/player/data/repositories/player_repository.dart)）：
   - 在 `_selectBestCodecTrack` 中，无精确匹配 `targetQn` 时，优先选择 `<= targetQn` 的最高可用清晰度（例如请求 `4K=120` 而稿件最高 `1080P=80` 时锁定 `80`；若全部高于 `targetQn` 则取最接近的最低清晰度），仅保留该单一清晰度的候选轨后再参与 `getCodecScore` 与码率排序。
   - 同步将 `fetchPlayUrl` 传入 `_selectBestCodecTrack` 的目标画质改为硬件上限校验后的 `safeQn`。
2. **画质列表与底栏同步展示刷新率（fps）及不可用/权限提示标签**（[play_url_model.dart](../../lib/models/video/play_url_model.dart)、[player_repository.dart](../../lib/features/player/data/repositories/player_repository.dart)、[tv_ugc_right_option_stack.dart](../../lib/features/player/presentation/ugc/tv_ugc_right_option_stack.dart)、[tv_ugc_control_overlay.dart](../../lib/features/player/presentation/ugc/tv_ugc_control_overlay.dart)）：
   - `VideoQualityItem` 新增 `frameRate`、`isStreamAvailable` 及 `displayLabel` / `statusBadge` / `isPlayable` 语义属性，按真实 DASH 轨帧率统一格式化展示（如 `超清 4K · 120fps`、`高清 1080P · 60fps`、`高清 1080P · 30fps`）。
   - 右侧画质选项栈为不可播档位渲染清晰状态标签（`硬件不支持` / `大会员` / `需登录`），点击不可用项弹出明确原因提示而不静默降级。
3. **新增回归测试**（[player_repository_quality_fallback_test.dart](../../test/player_repository_quality_fallback_test.dart)）：
   - 覆盖 4K 回退 1080P、4K 精确匹配、4K 120fps 超出 4K60 硬解上限自动回退 1080P60 并标注 `超清 4K · 120fps` + `硬件不支持` 等场景。

## 2. 为什么修改

旧回退逻辑在找不到 `id == 120` 轨时将所有清晰度轨混在一起直接按 `getCodecScore` 排序；由于 `480P (852x480)` 满足 `852 % 128 != 0` 触发 `hasHevcStrideRisk`，其 AVC 得分 `400` 高于标准 `1080P (1920x1080)` 的 HEVC 得分 `300`，导致所有非 4K 视频在偏好设为 4K 时都被错误切成了 480P。

## 3. 验证结果与遗留事项

- `flutter analyze`：0 issues。
- `flutter test`：249 / 249 全部通过（含新增 [player_repository_quality_fallback_test.dart](../../test/player_repository_quality_fallback_test.dart)）。
- `flutter build apk --release`：构建通过（`build/app/outputs/flutter-apk/app-release.apk`，59.2 MB）。
- 真机部署：已安装并拉起至 Android TV（`192.168.5.17:5555`）。
- 遗留事项：无。
