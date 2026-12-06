---
name: 播放器按视频类型统一封装与九项体验问题修复
description: 完成 UGC/PGC/LIVE 三类播放器按视频类型统一内聚封装，并修复右侧选项栈焦点、纯享长按 2x 倍速、进度条连续长按快进、番剧影视断点续播、搜索混合排版与焦点、弹幕尺寸与卡死、非 4 对齐分辨率花屏及 4K 黑白闪屏等九项问题。
---

# 播放器按视频类型统一封装与九项体验问题修复

## 1. 修改了什么

### 1.1 按视频类型统一封装三类高内聚播放器

- **UGC 播放器（动态投稿/普通视频）**：[`TvUgcPlayer`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/presentation/ugc/tv_ugc_player.dart) 及 [`TvUgcControlOverlay`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/presentation/ugc/tv_ugc_control_overlay.dart)、[`TvUgcRightOptionStack`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/presentation/ugc/tv_ugc_right_option_stack.dart)，统一服务于推荐页嵌入态、热门、历史、搜索、动态与全屏详情页（[`TvPlayerScreen`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/presentation/screens/tv_player_screen.dart)）。
- **PGC 播放器（番剧/电视剧/电影/纪录片/综艺）**：新建 [`TvPgcPlayer`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/presentation/pgc/tv_pgc_player.dart)，复用同一控制/焦点/弹幕内核，内置选集选项栈、底部剧集卡片组与清晰度/倍速/线路控制，并接入 [`TvBangumiPlayerScreen`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/bangumi/presentation/screens/tv_bangumi_player_screen.dart)。
- **LIVE 播放器（直播间）**：新建 [`TvLivePlayer`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/presentation/live/tv_live_player.dart)，共享纯净左上角标题+主播/人气、底部圆形→胶囊操作行、右侧透明 4px 直播间详情栈与扫码转发弹窗，接入 [`TvLivePlayerScreen`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/live/presentation/screens/tv_live_player_screen.dart)。

### 1.2 九项具体问题修复

1. **右侧选项栈焦点接管**（[`tv_ugc_right_option_stack.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/presentation/ugc/tv_ugc_right_option_stack.dart)）：为选项栈增加显式 `_entryFocusNode` 并在挂载、切类、一级↔二级切换后于下一帧请求焦点，解决呼出后无法用方向键/返回键操作的问题。
2. **纯享态长按 OK 2 倍速**（[`tv_ugc_player.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/presentation/ugc/tv_ugc_player.dart)、[`tv_player_screen.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/presentation/screens/tv_player_screen.dart)）：纯享播放态长按 OK 超过 380ms 自动切换至 2.0x 并在中间靠下显示简洁 `2x>>` 文本，松手恢复原倍速且不触发暂停/浮层；同时修复 `TvPlayerScreen` 的 `onSelectSpeed` 直连 `GlobalPlayerManager.setRateFor`。
3. **进度条连续长按加速快进/快退**（[`tv_ugc_control_overlay.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/presentation/ugc/tv_ugc_control_overlay.dart)）：将 `_UgcProgressBar` 升级为有状态组件，支持按住左右键持续递增步长（10s → 15s → 25s）即时刷新进度条并定位。
4. **番剧/电视剧/电影断点续播**（[`storage_service.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/storage/storage_service.dart)、[`bangumi_player_provider.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/bangumi/presentation/providers/bangumi_player_provider.dart)）：新增 `saveBangumiProgress` / `getBangumiProgress`，在心跳与退出第 0 毫秒落盘当前集 ID 与秒数，再次进入自动恢复集数与进度（>5s）。
5. **搜索页影视与视频混合排版与焦点**（[`tv_search_screen.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/search/presentation/screens/tv_search_screen.dart)）：将 `影视 / 番剧` 横向行收口进 `TvLazyVerticalGrid.header` 并由统一 `ClipRect` + 单一 `CustomScrollView` 承载，消除重叠穿模并修复视频首行按 Up 回到影视行。
6. **弹幕尺寸与偶发卡死防护**（[`tv_danmaku_overlay.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/danmaku/tv_danmaku_overlay.dart)）：基础字号从 `22.0` 收敛至 `18.5`（描边 `2.2`），增加 18 秒滚动硬 TTL、最小速度下限 `40px/s`、Ticker 暂停归零与清空重绘通知。
7. **非 4 对齐分辨率花屏/卡顿（如 `BV1jns16XEM1` 1922×1080）**（[`player_repository.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/data/repositories/player_repository.dart)）：在 `_selectBestVideoTrack` 中检测 `width % 4 != 0 || height % 4 != 0` 时优先选择 AVC (`avc1`) 规避电视 SoC HEVC 硬解 stride 对齐花屏。
8. **4K 播放中途偶发黑白闪屏**（[`TvMedia3PlayerManager.kt`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/android/app/src/main/kotlin/cloud/kitasaitamablues/bili_tv/TvMedia3PlayerManager.kt)）：关闭 ExoPlayer HDMI 自动帧率切换（`VIDEO_CHANGE_FRAME_RATE_STRATEGY_OFF`），显式设置 `VIDEO_SCALING_MODE_SCALE_TO_FIT` 并禁软解扩展抢占。

## 2. 为什么修改

- 统一按视频类型（UGC / PGC / LIVE）封装播放器后，推荐、热门、历史、搜索、影视、直播等任意入口均可直接复用同一套高内聚交互与状态机，避免不同页面重复维护独立控制条导致状态割裂。
- 解决大屏遥控器高频操作痛点（右侧选项栈失焦、倍速长按、长按拖动进度条、番剧重进丢失进度、搜索结果重叠）与真实硬件解码兼容问题（非对齐宽 HEVC 花屏、4K HDMI 切刷新率闪屏）。

## 3. 验证结果与遗留事项

- 单元测试与 Widget 测试：`flutter test` 全部 208 项通过（含 `TvUgcPlayer`、`TvPgcPlayer`、`TvLivePlayer`、长按 `2x>>` 倍速与 `StorageService` 番剧续播记忆）。
- Release 构建与真机验证：`flutter build apk --release` 成功构建（58.4MB），已安装至小米电视（`192.168.5.7:5555`）并实机验证：右侧透明 4px 选项栈打开即稳定获焦、D-Pad Down 正常移动、OK 入栈二级页、Back 逐级返回无残留，`AndroidRuntime:E` 与 `flutter:E` 均为 0。
