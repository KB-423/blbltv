---
name: PLAYER_OVERLAY_UNIFIED_LIFECYCLE
description: 统一全站 UGC/PGC/Live 播放器控制浮层生命周期：默认打开不显示浮层、起播/恢复播放自动启动 5 秒隐藏定时器、在浮层内任意按键或焦点移动均即时续期防止中途自动隐藏
---

# PLAN_20261220_PLAYER_OVERLAY_UNIFIED_LIFECYCLE

## 1. 修改了什么

1. **所有播放器状态默认不显示控制浮层**（[player_state.dart](../../lib/features/player/presentation/providers/player_state.dart)、[bangumi_player_state.dart](../../lib/features/bangumi/presentation/providers/bangumi_player_state.dart)、[live_player_state.dart](../../lib/features/live/presentation/providers/live_player_state.dart) 及对应 `.freezed.dart`）：
   - 将 `showControls` 默认值统一由 `true` 改为 `false`，确保从搜索、观看历史、频道、动态、收藏、追番、影视、直播等任意入口打开视频时默认均直接进入纯享播放，与推荐/热门页保持 100% 一致。
2. **统一 `TvUgcPlayer`（全站 UGC + PGC 共用）与 `TvLivePlayer` 控制浮层自动隐藏与交互续期**（[tv_ugc_player.dart](../../lib/features/player/presentation/ugc/tv_ugc_player.dart)、[tv_live_player.dart](../../lib/features/player/presentation/live/tv_live_player.dart)）：
   - `didUpdateWidget` 监听 `isPlaying` 变化：起播或从缓冲/暂停恢复播放（`false -> true`）时自动启动 5 秒自动隐藏定时器；暂停时取消定时器保持浮层可见。
   - 在 `_handleHardwareKey`（捕获浮层可见期的任意方向键/确认键/长按重复键，排除音量键）与 `FocusManager.instance.addListener`（捕获浮层内任意焦点切换）中统一续期 5 秒定时器，彻底杜绝在浮层中移动焦点时中途突然自动隐藏。
   - 切换稿件 `bvid` 时自动收起旧稿件的控制浮层，避免新视频起播后残留无定时器的浮层。
3. **新增专项回归测试**（[player_overlay_lifecycle_test.dart](../../test/player_overlay_lifecycle_test.dart)）：
   - 覆盖全部三类播放器默认隐藏、`isPlaying: false -> true` 自动启动隐藏、持续在浮层内移动焦点超过 5 秒不断续期、停止操作 5 秒后自动隐藏等场景。

## 2. 为什么修改

修复从搜索、历史等入口打开视频时控制浮层默认弹出且不自动关闭，以及在控制浮层内移动焦点过程中浮层突然自动隐藏的问题，确保全站同类型视频严格复用同一套播放器与浮层生命周期。

## 3. 验证结果与遗留事项

- `flutter analyze`：0 issues。
- `flutter test`：247 / 247 全部通过（含新增 [player_overlay_lifecycle_test.dart](../../test/player_overlay_lifecycle_test.dart)）。
- `flutter build apk --release`：构建通过（`build/app/outputs/flutter-apk/app-release.apk`，59.2 MB）。
- 真机部署：已安装并拉起至 Android TV（`192.168.5.17:5555`）。
- 遗留事项：无。
