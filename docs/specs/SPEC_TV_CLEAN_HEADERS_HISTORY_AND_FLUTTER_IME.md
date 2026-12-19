# SPEC_TV_CLEAN_HEADERS_HISTORY_AND_FLUTTER_IME

> [!NOTE]
> **状态：第 2/3 节（清理页面大标题与历史/设置分离）持续生效；第 1 节（纯 Flutter `TextField` IME 唤起）已由 `TvInlineNativeImeProxy.kt` 透明内联代理方案取代**（见 `docs/plans/PLAN_20261220_SEARCH_IME_WHITE_SCREEN_FIX.md`）。

## 1. 业务目标与触发按键

1. **移除搜索页原生弹出输入窗口，回归纯 Flutter `TextField` 原位输入并修复 `FlutterView` IME 唤起链路**：
   - 删除 `TvNativeSearchInputDialog.kt` 及 `openNativeSearchInput` 桥接，恢复搜索页原生 Flutter `TextField` 可编辑状态与方向键/返回键退出编辑逻辑。
   - 修复 `MainActivity.kt` 中 `showIme`：遍历 `android.R.id.content` 精准定位 `io.flutter.embedding.android.FlutterView`（不再回退 `decorView`），确保焦点与输入连接激活（必要时 `restartInput(flutterView)`），使用 `SHOW_FORCED` 唤起，**移除废弃且会误关冷启动输入法的 `toggleSoftInput`**，并将可见性等待窗口延长至 `2200ms` 以覆盖搜狗 TV 输入法约 1.5s 的冷启动耗时。
2. **全应用彻底清理冗余页面大标题与装饰废话文本**：
   - 直播、频道、动态、追番、搜索、历史、账号/设置共 7 个页面全部移除 `TvPageHeader` 的眉标（eyebrow）、大标题、说明描述以及「账号已连接 / 游客模式」等装饰性文案。
   - 各页面顶部直接进入核心内容区或筛选/搜索功能行，原有有效操作按钮（如刷新、分区标签、排序筛选等）保留并融入紧凑功能行。
3. **彻底拆分「历史」与「个人中心（头像）」两条入口**：
   - 顶栏「历史」（`RoutePaths.history` 或 `RoutePaths.user` 历史片库路由）：进入后**直接展示**【观看历史 / 我的收藏 / 我的追番】Tab 与对应视频网格，移除个人信息卡片与「观看历史 · 我的收藏 · 我的追番」二级跳转按钮（未登录时直接展示扫码登录面板）。
   - 顶栏「头像」（`RoutePaths.settings` / 账号设置路由）：进入精简账号与设置页，整合账号信息（头像、昵称、退出登录或扫码登录）与系统设置，无冗余大标题与状态标签。

## 2. 严格作用域边界

- **Android 原生层**：删除 `TvNativeSearchInputDialog.kt`，清理 `MainActivity.kt` 中的弹窗代码并修复 `showIme` 逻辑。
- **Dart IME 边界**：从 `TvImeGateway` 与 `MethodChannelTvImeGateway` 移除 `promptSearchInput` / `TvSearchInputResult`，保持单一 `show` / `hide` / `openDiagnostics` 契约。
- **路由与顶栏**：在 `RoutePaths` / `app_router.dart` / `tv_top_bar.dart` 中将「历史」与「头像（账号/设置）」绑定到各自独立路由并保持顶栏选中态互斥准确。

## 3. 交互与焦点契约

1. 搜索页进入时默认落焦搜索框（`SearchInput`），按 `OK` 进入 `TextField` 编辑态并调用修复后的 `showIme`，按 `Up` / `Down` / `Back` 退出编辑态并收起键盘。
2. 历史页进入时直接落焦【观看历史 / 我的收藏 / 我的追番】首 Tab 或内容区，按 `Up` 返回顶栏「历史」图标。
3. 头像页进入时直接落焦账号操作或首条设置项，按 `Up` 返回顶栏「头像」图标。

## 4. 互斥、取消和清理机制

- `MainActivity.kt` 中 `showIme` 使用单一 `Handler` 令牌，在 `hideIme` 或 `onDestroy` 时取消未完成的轮询回调，避免延迟误触发。
- 页面销毁或路由切换时自动注销 `TvFocusMemoryController` 与内容焦点回调。

## 5. 验收与测试方法

1. 更新 `test/search_screen_test.dart`、`test/settings_screen_test.dart` 及涉及 `TvPageHeader` / 用户页的测试用例，确保 `flutter test` 全量通过。
2. 构建 `flutter build apk --release`，安装到小米电视 `192.168.5.7:5555` 真机实测：
   - 搜索页无弹出新窗口、原位聚焦唤起输入法；
   - 全页面无眉标/大标题/说明废话；
   - 顶栏「历史」直出历史/收藏/追番内容，「头像」进入精简账号与设置页。
