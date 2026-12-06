---
name: Inline Native EditText IME, Clean Search, Hardware-Gated HDR Quality, TopBar Collapse & Rail OK Hide Plan
description: Implemented invisible native EditText proxy with D-pad exit, removed search empty placeholder card, gated HDR/4K quality options by hardware display and codec capabilities, restored topbar compact collapse (avatar + time), and changed rail OK on playing video to enter pure playback.
---

# 隐形 EditText 输入法、HDR 画质能力约束、顶栏缩略与导轨 OK 隐藏实施记录

## 1. 修改了什么

1. **隐形原生 `EditText` 代理（无弹窗 + 方向键切焦）**：
   - 新增 [TvInlineNativeImeProxy.kt](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/android/app/src/main/kotlin/cloud/kitasaitamablues/bili_tv/TvInlineNativeImeProxy.kt)：在 `android.R.id.content` 内挂载 1×1px 全透明原生 `EditText`，无任何弹窗遮挡；通过 `TextWatcher` 实时将输入同步回 Flutter 搜索框，监听 `IME_ACTION_SEARCH` 提交搜索，并通过 `OnKeyListener` 支持编辑态下按上下左右/返回键收起键盘并切走焦点。
   - 更新 [MainActivity.kt](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/android/app/src/main/kotlin/cloud/kitasaitamablues/bili_tv/MainActivity.kt)、[tv_ime_service.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/services/tv_ime_service.dart)、[method_channel_tv_ime_gateway.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/native/method_channel_tv_ime_gateway.dart) 与 [tv_search_screen.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/search/presentation/screens/tv_search_screen.dart) 接入 `startInline` / `stopInline` / `inlineEvents`。
2. **移除搜索页未搜索占位卡片**：
   - 在 [tv_search_screen.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/search/presentation/screens/tv_search_screen.dart) 中移除「探索精彩视频」引导卡片，未搜索时保持干净留白。
3. **设置页画质选项增加 HDR 并受硬件解码能力约束**：
   - 更新 [tv_settings_screen.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/settings/presentation/screens/tv_settings_screen.dart)：同时读取 `displayCapabilityProvider` 与 `codecCapabilityProvider`，仅当设备硬件支持时才开放「杜比视界（126）」「HDR 真彩（125）」「4K 超清（120）」，并对超过当前设备解码上限的历史存储值自动向下钳位。
4. **恢复顶栏展开 / 缩略双形态**：
   - 更新 [tv_top_bar.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/main/presentation/widgets/tv_top_bar.dart)：在 `TopBarDisplayMode.compact` 态下通过 `AnimatedOpacity` + `AnimatedSlide` 将左侧分类导航与搜索/历史按钮动画收起，仅保留右上角玻璃胶囊内的「用户头像 + 当前时间」，并保持顶栏高度恒定避免布局跳动。
   - 在 [tv_recommend_rail.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/home/presentation/widgets/tv_recommend_rail.dart) 与 [tv_popular_rail.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/popular/presentation/widgets/tv_popular_rail.dart) 中，焦点沉入导轨内容区时调用 `topBarDisplayModeProvider.notifier.showCompact()`。
5. **导轨 OK 键按在当前播放项时隐藏导轨**：
   - 更新 [tv_recommend_rail.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/home/presentation/widgets/tv_recommend_rail.dart) 与 [tv_popular_rail.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/popular/presentation/widgets/tv_popular_rail.dart)：对正在播放的视频按 OK 调用 `notifier.enterPurePlayback()` 直接隐藏导轨进入纯享播放，不再暂停播放。

## 2. 为什么修改

逐项解决小米电视真机使用中的 5 项体验短板：在保持单搜索框无弹窗的前提下 100% 稳定唤起搜狗 TV 输入法并支持方向键切焦、清除不成熟的空态引导卡片、按真实硬件能力开放 HDR/4K 画质、补回内容区驱动的顶栏缩略动画，以及修正导轨当前播放项按 OK 误暂停的问题。

## 3. 验证结果和遗留事项

- **Flutter 全量测试**：`flutter test` 全部 **197 项通过**（含 `search_screen_test.dart`、`settings_screen_test.dart`、`main_shell_layout_test.dart`、`topbar_rail_handoff_test.dart`、`spec_006_state_management_and_transition_test.dart`）。
- **Release 构建**：`flutter build apk --release` 成功产出 `build/app/outputs/flutter-apk/app-release.apk`（58.3MB）。
- **小米电视真机实测（`192.168.5.7:5555`）**：
  - 搜索页无占位卡片、无弹窗，按 OK 立即唤起搜狗 TV 输入法；
  - 首页焦点下移进入导轨后，顶栏平滑收起为右上角「头像 + 当前时间」；
  - 导轨当前正在播放的视频按 OK 后立即隐藏导轨进入全屏纯享播放且保持播放不中断。
