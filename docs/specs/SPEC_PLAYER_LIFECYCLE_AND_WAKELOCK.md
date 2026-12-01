# SPEC-014: 播放器唤醒锁与系统前后台生命周期同步规范

## 1. 业务目标与触发条件
1. **防电视睡眠（WakeLock + KeepScreenOn）**：
   - 播放器在全屏播放页（点播 `player:*`、番剧 `bangumi:*`、直播 `live:*`，含暂停状态）及推荐/热门全屏背景流（`recommend` / `popular`）挂载播放期间，必须持有屏幕常亮与网络唤醒锁，防止电视进入屏保或系统休眠。
   - 离开播放宿主或应用退后台时立即释放唤醒锁与常亮标志。
2. **切后台再切回零黑屏自愈**：
   - 用户在播放过程中按 Home 键或切换至其他应用（`onStop`），再切回 `bili_tv`（`onStart` / `onResume`）时，播放器必须无缝从切后台前断点自动恢复播放与画面渲染，**严禁黑屏或丢弃当前会话**。

## 2. 严格作用域边界（Scope & Boundary）
- **唤醒锁作用域**：
  - 仅在原生层存在活跃媒体归属（全屏页 `player:*` / `bangumi:*` / `live:*` 或正在激活挂载的 `recommend` / `popular`）且应用处于前台时激活 `WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON`。
  - 仅当 `ExoPlayer` 处于播放/缓冲状态时由 `C.WAKE_MODE_NETWORK` 持有 CPU/Wi-Fi 唤醒锁。
  - 静态页面（历史、收藏、搜索、设置、直播大厅列表）及退后台期间不得持有屏幕常亮。
- **生命周期作用域**：
  - `onAppBackground`（`Activity.onStop` 且非配置变更）仅执行**暂停与断点保存**，保留 `activeOwnerId`、`activeSession` 与 `lastMountArgs`。
  - 仅 `onAppDestroy`（`Activity.onDestroy`）执行 `stopAndDisposeForExit()` 彻底销毁资源。

## 3. 交互与状态契约
1. **退后台契约（`onAppBackground`）**：
   - 记录切后台前是否正在播放（`wasPlayingBeforeBackground`）及当前精准进度（`savedPositionMs`）。
   - 暂停 `ExoPlayer` 音频与解码输出，释放 `FLAG_KEEP_SCREEN_ON`。
   - Dart 层 `GlobalPlayerManager` 保留 `activeOwnerId` 与 `activeSession`，仅将 `isPlaying` 置为 `false`。
2. **回前台契约（`onAppForeground`）**：
   - 重新校验 `SurfaceView` 挂载与 `exo.setVideoSurfaceView(surfaceView)` 绑定（应对 Android 退后台销毁 `Surface` 后重建的新 `SurfaceHolder`）。
   - 若切后台前存在活跃媒体且之前处于播放状态：
     - 点播流（`!isLiveStream`）：从 `savedPositionMs` 自动恢复播放；若底层处于 `STATE_IDLE` 或 `MediaCodec` 在后台被系统回收，按原 `lastMountArgs` + `savedPositionMs` 自动重建源并起播。
     - 直播流（`isLiveStream`）：调用 `seekToDefaultPosition()` + `prepare()` 自动重连最新直播前沿并起播。
   - 重新激活 `FLAG_KEEP_SCREEN_ON`。

## 4. 互斥与清理机制
- 若用户在外部深度链接或退出时直接销毁 Activity（`onAppDestroy`），清理 `lastMountArgs`、`wasPlayingBeforeBackground`、释放 `ExoPlayer` 与 `FLAG_KEEP_SCREEN_ON`。
- 所有前后台切换状态更新均通过 `epoch` 校验，不越权覆盖新发起的切流请求。
