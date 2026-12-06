---
name: Clean Page Headers, Split History/Account Routes & Pure Flutter IME Plan
description: Removed native search popup dialog, fixed MainActivity FlutterView showIme logic, removed TvPageHeader boilerplate from all 7 pages, and split top-bar History (direct History/Favorites/Bangumi tabs) from Avatar (Account & Settings).
---

# 全页面精简标题、历史/账号拆解与搜索原位输入法实施记录

## 1. 修改了什么

1. **规范文档**：
   - 新增 [SPEC_TV_CLEAN_HEADERS_HISTORY_AND_FLUTTER_IME.md](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/docs/specs/SPEC_TV_CLEAN_HEADERS_HISTORY_AND_FLUTTER_IME.md)。
2. **移除搜索弹窗并优化 `FlutterView` IME 唤起链路**：
   - 删除 `TvNativeSearchInputDialog.kt`，还原 [tv_ime_service.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/services/tv_ime_service.dart) 与 [method_channel_tv_ime_gateway.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/native/method_channel_tv_ime_gateway.dart)。
   - 更新 [MainActivity.kt](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/android/app/src/main/kotlin/cloud/kitasaitamablues/bili_tv/MainActivity.kt)：`showIme` 明确查找 `FlutterView`、必要时调用 `restartInput(flutterView)`、移除废弃的 `toggleSoftInput`、将可见性轮询窗口放宽至 `2200ms`。
   - 更新 [tv_search_screen.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/search/presentation/screens/tv_search_screen.dart)：恢复纯 Flutter `TextField` 原位编辑并移除顶部 `TvPageHeader`。
3. **全应用 7 个页面清理冗余大标题与状态废话**：
   - 移除 [tv_search_screen.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/search/presentation/screens/tv_search_screen.dart)、[tv_user_screen.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/user/presentation/screens/tv_user_screen.dart)、[tv_settings_screen.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/settings/presentation/screens/tv_settings_screen.dart)、[tv_live_screen.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/live/presentation/screens/tv_live_screen.dart)、[tv_channel_screen.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/channel/presentation/screens/tv_channel_screen.dart)、[tv_dynamics_screen.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/dynamics/presentation/screens/tv_dynamics_screen.dart)、[tv_bangumi_screen.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/bangumi/presentation/screens/tv_bangumi_screen.dart) 中的 `TvPageHeader`（眉标、大标题、说明文案与「账号已连接」装饰标签），保留直播/追番的刷新与回顶功能按钮。
4. **拆分「历史」与「头像（账号/设置）」两条入口**：
   - 更新 [tv_user_screen.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/user/presentation/screens/tv_user_screen.dart)：移除个人信息概览页与二级入口按钮，登录后直接展示【观看历史 / 我的收藏 / 我的追番】Tab 与视频网格。
   - 更新 [tv_top_bar.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/main/presentation/widgets/tv_top_bar.dart) 与 [tv_settings_screen.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/settings/presentation/screens/tv_settings_screen.dart)：顶栏「头像」直达精简账号与设置页（`RoutePaths.settings`），与顶栏「历史」（`RoutePaths.user`）彻底独立。

## 2. 为什么修改

消除多余的弹出搜索窗口与各页面冗余标题/装饰文案，让电视大屏直达核心内容；同时把历史片库与账号/设置彻底拆分，减少遥控器无效按键层级。

## 3. 验证结果和遗留事项

- **Flutter 测试**：`flutter test` 全部 **197 项通过**。
- **Release 构建**：`flutter build apk --release` 成功产出 `build/app/outputs/flutter-apk/app-release.apk`（58.4MB）。
- **小米电视真机验证（`192.168.5.7:5555`）**：
  - 搜索页、历史页（直出观看历史/我的收藏/我的追番 Tab 与视频网格）、头像账号/设置页均已去除冗余大标题与废话文本，入口拆分准确。
  - **真机实测结论（遗留事项）**：在小米电视 `MiTV MFFU0`（搜狗 TV 输入法）上，即使修复 `FlutterView` 定位、`restartInput`、去除 `toggleSoftInput` 并将超时放宽至 2.2s，纯 Flutter `TextField` 仍无法被搜狗 TV 输入法响应（电视端提示「电视输入法暂未响应」）。如需在不弹新窗口的前提下 100% 稳定唤起搜狗 TV 输入法，建议后续采用「隐形原生 `EditText` 代理层（无弹窗，实时同步文本到当前搜索框）」。
