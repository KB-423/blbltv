# SPEC-011: `mountMedia` 媒体装配状态同步与防冻结起播规范

> **规范状态**：已批准 (APPROVED)  
> **适用版本**：Bili for TV 1.0.0+  
> **关联规范**：SPEC-008 (`SPEC_PLAYER_CLEAN_KERNEL_AND_PAGE_STATE_REFACTOR.md`)、SPEC-009 (`SPEC_PLAYER_SURFACE_PREWARM_AND_LIFECYCLE.md`)

---

## 1. 业务目标与问题根因

### 1.1 问题表现
从「个人中心 → 观看历史 (`TvHistoryTab`)」等进入全屏详情播放器 (`TvPlayerScreen`) 时，视频停留在首帧 `00:00` 冻结不动，底部控制栏按钮却显示为播放中图标（`||`）；拖动或点击快进/快退进度条时，画面会切换到目标时间点对应的帧，但仍然保持静止无法连续播放。

### 1.2 技术根因
1. `TvPlayerScreen`、`TvBangumiPlayerScreen` 与 `TvLivePlayerScreen` 统一经由 `GlobalPlayerManager.mountMedia(..., autoPlay: true)` 挂流；
2. `mountMedia` 先以 `autoPlay: false` 调用 `loadMedia(...)`，在确认 `activeOwnerId` 与 `_ownerEpoch` 未被其他宿主抢占后再调用 `GlobalPlayerManager.play()` 统一起播；
3. `loadMedia` 内部先将底层 `mpv` 设为 `pause = yes`，再调用 `media_kit` 的 `await p.open(Media(...), play: false)`；而 `media_kit` 的 `open()` 会先调用 `stop(open: true)`，将 `p.state.playlist` 重置为空列表 `Playlist([])`，随后再异步通过原生属性回调回填 `playlist`；
4. 因此当 `loadMedia(..., autoPlay: false)` 返回并紧接着调用 `GlobalPlayerManager.play()` 时，`p.state.playlist.medias.isEmpty` 仍为 `true`，导致 `play()` 误判为空媒体并提前 `return`（仅把状态机 `state.isPlaying` 设为 `true` 而不调用 `p.play()`），`libmpv` 始终卡在 `pause = yes`；
5. 同理，`pause()`、`stop()`、`seekTo()`、`setRate()` 若单独依赖 `p.state.playlist.medias.isEmpty` 或 `p.state.playing`，均会在 `open()` 后异步窗口期内发生控制静默失效。

---

## 2. 作用域边界 (Scope & Boundary)

- **适用对象**：`GlobalPlayerManager`（`lib/core/player/global_player_manager.dart`）内部所有涉及媒体装载、启停与速率/进度控制的方法：`mountMedia`、`loadMedia`、`play`、`pause`、`stop`、`seekTo`、`setRate`、`bindOwner`、`unbindOwner`、`_disposeKernel`。
- **上层影响面**：所有调用 `mountMedia` 的全屏详情播放页（`PlayerNotifier`：历史/收藏/搜索/分区、`BangumiPlayerNotifier`：番剧、`LivePlayerNotifier`：直播）与控制接口。
- **兼容性边界**：必须继续保持无流场景（如单元测试传入 `videoUrl: ''`）的安全空保护语义，不向未装载媒体的 `Player` 误发无意义底层指令或抛异常。

---

## 3. 交互与状态契约 (State & Playback Contract)

1. **同步媒体装载态（`_hasLoadedMedia`）**：
   - `GlobalPlayerManager` 必须维护同步布尔标记 `_hasLoadedMedia`；
   - `loadMedia()` 在完成 `await p.open(...)` 后立即设置 `_hasLoadedMedia = true`；
   - 所有执行过 `_player?.stop()` 或销毁内核的路径（`bindOwner`、`unbindOwner`、`mountMedia(hasVideo: false)`、`stop()`、`_disposeKernel()`）必须同步将 `_hasLoadedMedia` 复位为 `false`；
   - 内部通过统一判定 helper `_hasMedia(Player p) => _hasLoadedMedia || p.state.playlist.medias.isNotEmpty` 检查媒体是否已挂入。
2. **禁止 `play()` / `pause()` 依赖 `p.state.playlist.medias.isEmpty` 或 `p.state.playing` 短路**：
   - `play()` 仅在 `p == null` 或 `!_hasMedia(p)` 时安全短路，否则必须调用 `await p.play()` 将底层 `pause = false` 下发至 `libmpv`，并更新 `state.isPlaying = true`；
   - `pause()` 仅在 `p == null` 或 `!_hasMedia(p)` 时安全短路，否则必须调用 `await p.pause()` 并更新 `state.isPlaying = false`。
3. **统一 `stop()` / `seekTo()` / `setRate()` 门控**：
   - 均通过 `!_hasMedia(p)` 判定是否有活跃媒体；
   - `stop()` 只要 `_hasMedia(p)` 为真，无论当前是否处于暂停态，均须调用 `await p.stop()` 卸载轨道并复位 `_hasLoadedMedia = false`。

---

## 4. 清理与互斥机制 (Cancellation & Teardown)

- 当 `bindOwner` 切换宿主或 `unbindOwner` 释放宿主时，在 `stop()` 完成同时复位 `_hasLoadedMedia = false`；
- 若 `mountMedia` 在 `await loadMedia(..., autoPlay: false)` 期间检测到 `activeOwnerId` 或 `_ownerEpoch` 已被新宿主抢占，仍立即保持/调用 `p.pause()` 并返回 `false`，严禁越权呼出 `play()`；
- 在 `_disposeKernel()` 释放底层 `Player` 前同步重置 `_hasLoadedMedia = false`。
