---
name: tv-debug-perf-optimization
description: 优化 Android TV（如 MiTV mt5877）在 Debug 模式下的帧率与遥控器响应速度：默认关闭极客面板每秒 8 次属性轮询、在 Android 端默认关闭视频上方的每帧 BackdropFilter 高斯模糊、并降噪 TvFocusTracker 同步按键日志输出。
---

# PLAN_20261128_TV_DEBUG_PERF_OPTIMIZATION

## 为什么修改
1. **Debug 极客面板自启争抢解码线程**：`playerDebugOverlayProvider` 在 `kDebugMode` 默认开启，每秒触发 1 次 `getTelemetrySnapshot()`（连续 8 次跨平台 `getProperty` 查询）并重绘。
2. **`BackdropFilter` 实时高斯模糊压垮电视 GPU**：`GlassContainer` 在 60fps 视频纹理之上默认执行 `sigma=20` 离屏高斯模糊，在 4 核 `mt5877` TV 上导致严重掉帧。
3. **每次按键触发同步 `debugPrint` + FFI 写入**：`TvFocusTracker` 每次按键与焦点切换都同步输出 `INFO` 日志并经 WiFi ADB 回传，阻塞主线程。

## 修改了什么
1. [`player_provider.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/presentation/providers/player_provider.dart)：`PlayerDebugOverlayNotifier.build()` 默认返回 `false`，改为由控制栏按钮按需开启。
2. [`glass_container.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/widgets/glass_container.dart)：新增 `enableBlur` 参数；Android 平台默认跳过 `BackdropFilter` 实时模糊，保留半透明渐变与微光描边。
3. [`tv_focus_tracker.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/services/tv_focus_tracker.dart)：常规按键与焦点追踪日志降级为 `Level.FINE`，仍保留内存环形快照与失焦 `warning` 导出能力。
