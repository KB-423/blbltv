# SPEC-009: Android Surface 精确预热防重头播放、音画同步及退出双播根治规范

> **编号**：SPEC-009  
> **状态**：已落地并真机验证 (Implemented & Verified on `MiTV_MFFU0`, Android 14)  
> **涉及模块**：`TvPlayerEngineHelper`、`GlobalPlayerManager`、`PlaybackSession`、`VideoPlayInfo`、`PlayerRepository`、`TvMainShell`、`MainActivity`

---

## 1. 问题现象

在 Android TV 实体设备（小米电视 `MiTV_MFFU0`，Android 14）联调期间，集中暴露出两个严重影响播放体验的问题：

1. **首个视频 / 退出重开后播放十几秒突然从 `0:00` 重头播放，并伴随严重音画不同步**：
   - App 冷启动自动播放第 1 个视频，或退出后二次重开进入首页起播时，前 10–20 秒播放正常；
   - 到达约 10 秒（高码率）或 20 秒（常规分辨率）节点时，视频画面瞬间跳回 `0:00` 重新播放，而独立音轨仍停留在原时间轴或出现 `1.64x` 异常追帧追赶，导致严重音画错位。
2. **退出应用后后台仍在播放，二次打开出现新旧双实例同时发声**：
   - 退出 App 后底层播放音轨未在 `FlutterEngine` / Activity 销毁前彻底释放；
   - 用户再次打开应用时创建新的播放内核，与残留的旧播放音频叠加形成双播。

---

## 2. 根本原因剖析 (Root Cause Analysis)

### 2.1 开播十几秒后跳回 `0:00` 并音画不同步的底层链路

通过开启真机 `libmpv` (`MPVLogLevel.debug`) 与内核流轨迹追踪，捕获到以下完整触发链：

1. **固定 `1920x1080` 异步预热与真实流分辨率不匹配**：
   - 此前 `prewarmAndroidSurface` 仅按固定 `1920x1080` 异步发起 `VideoOutputManager.SetSurfaceSize`，且 `waitForSurfaceReady` 位于 `p.open()` 之后。
   - 当推荐流实际视频分辨率非 `1920x1080`（真机实测常见如 `854x480`、`960x720`、`1600x1080`），或二次重开时 `p.open()` 先于异步预热完成运行，都会导致开流时 Surface 未处于最终匹配的 `wid`。
2. **`media_kit_video` 在 `p.open()` 后二次 Resize 重建 `wid`**：
   - `p.open()` 拉起解复用器（`lavf`）并开始通过 `ffmpeg` 下载首批缓存数据（`cached range 0` 约为 `0s <-> 9.97s` 或 `0s <-> 19.99s`）。
   - 随后 `mpv` 探测到首帧 `videoParams(dw, dh)`，`AndroidVideoController` 内部的 `videoParamsSubscription` 随即调用 `VideoOutputManager.SetSurfaceSize(dw, dh)`。
   - 查看 `media_kit_video` 原生层 `VideoOutput.java` 可知：只要 `(width, height)` 与当前 `surfaceProducer` 不完全一致，便会重新调用 `surfaceProducer.setSize(width, height)` 与 `onSurfaceAvailable()`，生成**全新 JNI 指针 `wid`** 并回调 Dart 侧 `VideoOutput.Resize`。
3. **`widListener` 强制 `vo=null -> vo=gpu` + `player.seek(Duration.zero)` 击穿缓存索引**：
   - 每次 `wid` 变更都会触发 `AndroidVideoController.widListener`，在锁内连续下发：
     `vo='null'` → `wid='<newWid>'` → `vo='gpu'` → `player.seek(Duration.zero)`。
   - 此时 `lavf` 已经预读取到文件后段（真机日志：`ffmpeg: stream level seek from 1196032 to 4629`），`vo` 切换与 `seek(0)` 强制将底层 `ffmpeg` HTTP 流指针回绕到文件起始偏移（`4629` 字节），而 `mpv` 内存包缓存仍保留着已经下载的 `0 <-> 10~20s` 数据段。
   - **最终引爆点**：当本地 `cached range 0` 播放耗尽（约第 11 秒或第 20 秒），解复用器向 `ffmpeg` 请求下一包数据时，直接从已被回绕的 `4629` 偏移读出 `t = 0.000000` 的视频帧，`mpv` 告警：
     `[warn] cplayer: Invalid video timestamp: 11.880125 -> 0.000000`
     随后播放进度瞬间归 `0`，且音视频双轨时间戳彻底分裂。

### 2.2 退出后后台残留与重开双播成因

1. **退出链路未等待原生句柄同步销毁**：
   - 此前销毁动作多为异步触发（如 `Future.microtask` 或直接调用 `SystemNavigator.pop()`），Android `MainActivity.onDestroy()` / `super.onDestroy()` 销毁 `FlutterEngine` 与 Dart Isolate 时，底层 C++ `libmpv` (`mpv_destroy` / OpenSL ES `AudioTrack`) 尚未完成 `stop()` 与 `dispose()`，导致原生线程残留在系统进程中继续发声。
2. **生命周期信号与唯一内核未建立 1:1 强绑定**：
   - 仅依赖路由页面局部 `dispose()` 无法覆盖按 `Home` 退后台、系统 `onStop()` 以及 `Back` 退出后同 Isolate 内重开等全部入口。

---

## 3. 解决办法与架构落地 (Solution)

### 3.1 `p.open()` 前按流真实宽高精确预热，并封堵开流后二次 Resize

1. **全链路透传视频流真实宽高 (`width` / `height`)**：
   - [play_url_model.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/models/video/play_url_model.dart)：为 `VideoPlayInfo` 增加 `width` 与 `height` 字段；
   - [player_repository.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/data/repositories/player_repository.dart)：在 `fetchPlayUrl` 中直接从选中的 DASH 视频轨提取 `selectedVideo['width']` 与 `selectedVideo['height']`；
   - [playback_session.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/player/playback_session.dart)：为 `PlaybackSession` 增加 `videoWidth` 与 `videoHeight`，并由 [recommend_player_provider.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/home/presentation/providers/recommend_player_provider.dart)、[popular_player_provider.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/popular/presentation/providers/popular_player_provider.dart)、[player_provider.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/presentation/providers/player_provider.dart)、[bangumi_player_provider.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/bangumi/presentation/providers/bangumi_player_provider.dart) 全量透传至 `GlobalPlayerManager`。
2. **精确匹配尺寸与取消 `videoParamsSubscription`**：
   - [tv_player_engine_helper.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/utils/tv_player_engine_helper.dart)：改造 `prewarmAndroidSurface(player, videoController, {width, height})`：
     - 先取消 `AndroidVideoController` 默认的 `videoParamsSubscription`，彻底禁止 `p.open()` 后因 SAR 差异、多轮探测或动态流尺寸变化再次调用 `SetSurfaceSize`；
     - 若当前 `Surface` 的 `wid` 已存在且 `rect` 宽高已匹配目标流 `(targetW, targetH)`，直接复用既有 `wid`；
     - 否则调用 `VideoOutputManager.SetSurfaceSize` 设置目标尺寸（未知分辨率如直播/DURL 兜底 `1920x1080`），并等待 `wid` 与 `rect` 更新完成。
3. **将 Surface 就绪闸门严格前置到 `p.open()` 之前**：
   - [global_player_manager.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/player/global_player_manager.dart)：在 `loadMedia` 中，必须在执行 `await p.open(..., play: false)` **之前**，顺序完成：
     1. `await TvPlayerEngineHelper.prewarmAndroidSurface(p, _videoController!, width: targetW, height: targetH);`
     2. `await TvPlayerEngineHelper.waitForSurfaceReady(_videoController!);`（等待 `wid != null` 且 `widListener` 锁内 `vo=gpu` / 闲置期 `seek(0)` 完全落地）；
     3. 再执行 `p.open(..., play: false)` 与统一起播 `p.play()`。
   - **效果**：`ffmpeg`/`lavf` 开流之后 `wid` 恒定不变、`widListener` 零次触发、`lavf` 不再被强制回绕。

### 3.2 `GlobalPlayerManager` 与 `libmpv` 1:1 生命周期强绑定及同步退出销毁

1. **可等待的同步停播释放**：
   - [tv_player_engine_helper.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/utils/tv_player_engine_helper.dart)：`safeDisposePlayer(Player? player)` 返回 `Future<void>`，按序 `await player.setVolume(0)` → `await player.stop()` → `await player.dispose()`。
2. **全局唯一内核与重建守卫**：
   - [global_player_manager.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/player/global_player_manager.dart)：
     - 通过 `_ensureKernel()` 保证进程内最多存在 1 份 `Player` + `VideoController`，退出销毁后再重开可安全重建；
     - 监听 Flutter `didChangeAppLifecycleState` 与 Android 原生通道 `_lifecycleChannel`（`onAppBackground` / `onAppDestroy`）：`inactive`/`paused`/`hidden`/`onAppBackground` 立即暂停；`detached`/`onAppDestroy` 立即执行 `stopAndDisposeForExit()`。
3. **Android 原生层与 Shell 退出闭环**：
   - [MainActivity.kt](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/android/app/src/main/kotlin/cloud/kitasaitamablues/bili_tv/MainActivity.kt)：在 `onStop()`（非配置变更）与 `onDestroy()` 中主动通知 `LIFECYCLE_CHANNEL`。
   - [tv_main_shell.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/main/presentation/screens/tv_main_shell.dart)：触发确认退出时，先 `await stopAndDisposeForExit()` 等待原生音频与 `libmpv` 句柄彻底销毁，再调用 `SystemNavigator.pop()` 退出 Activity。

---

## 4. 真机与自动化验证记录

- **真机测试设备**：`MiTV_MFFU0` (`192.168.5.7:5555`)，Profile AOT 与 Release APK 实测：
  - 冷启非 `1080p` 视频（`BV1vv14zAEjg`, `960x720`）持续播放超过 25s–55s：`wid` 仅在 `p.open()` 前切换完成，开流后 `wid CHANGED` 0 次、`Invalid video timestamp` 0 次、`POSITION JUMP BACKWARD` 0 次；
  - 播放中切换视频（`BV1wxsg6YEQK`, `1920x1080`）：`p.open()` 前预对齐至 `1920x1080`，开流后无二次 `wid` 重建或时间戳回跳；
  - `KEYCODE_HOME` 退后台立即暂停；`KEYCODE_BACK` 退出至桌面后，`adb shell dumpsys media.audio_flinger` 核验当前进程 `AudioTrack` 触发 `AT::remove`，活跃音轨归 `0`；二次打开后（`BV1sdWa6tEHW`, `960x720`）仅存在 1 个活跃播放实例且播放无回跳。
- **静态分析与单测**：
  - `dart analyze --no-fatal-warnings`：0 errors；
  - 回归测试（`spec_008`、`recommend_player_test`、`spec_002`、`home_feed_test`、`spec_001`）：24/24 全部通过。
