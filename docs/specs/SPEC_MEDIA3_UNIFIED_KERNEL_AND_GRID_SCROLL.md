# SPEC-013: 原生 Media3 统一播放内核、并发原子状态机与网格滚动规范

## 1. 业务目标与触发条件
1. **彻底淘汰 `libmpv` (`media_kit`) 及其历史补丁**：将 Android 播放内核统一迁移至原生 **Jetpack Media3 (`ExoPlayer`)**，复用 `MainActivity` 透明 `FlutterView` 底层原生 `SurfaceView`，通过 `MergingMediaSource` 原生合并 B 站分离 DASH `.m4s` 音视频双流，并在底层消除静音残留、封面锁死、画面冻结与 Surface 重建重头播等问题。
2. **全量网格页（历史、收藏、直播、追番、搜索）遥控器丝滑滚动**：按下方向键（D-Pad Down/Up）浏览任意长网格列表时，视口必须自动跟随焦点平滑滚动，且不能因 `GridView.builder` 懒加载 `cacheExtent` 截断导致焦点卡死。
3. **清理废弃代码**：移除 `media_kit` / `media_kit_video` / `media_kit_libs_video` 依赖、`TvPlayerEngineHelper`、`TvHdrVideoSurfaceManager`、`TvNativeSurfaceService` 反射 `--wid` / `SetSurfaceSize` 预热等旧逻辑。

## 2. 严格作用域边界（Scope & Boundary）
- **网格滚动作用域**：
  - 生效于所有使用 `TvFocusGroup` 包裹的可滚动网格/列表容器（`TvHistoryTab`、`TvFavoritesTab`、`TvLiveScreen`、`TvBangumiScreen`、`TvSearchScreen`）。
  - 当焦点位于真实数据末尾且物理滚动条已触底（`pixels >= maxScrollExtent - 1`）时，保持 `TvEdgeBehavior.stop` / `onExit` 边界拦截不越界；**仅当下方仍有未滚入视口的物理内容时，允许并驱动 `Scrollable` 向下步进**。
- **播放器内核作用域**：
  - 所有音频/视频播放（首页推荐背景、热门背景、全屏点播、番剧全屏、直播全屏）统一通过 `GlobalPlayerManager` 单例调度。
  - 在非 Android 测试环境（如 `flutter test` Linux 宿主）下，`TvPlayerBackend` 自动降级为无原生 Channel 阻塞的可控测试后端（或可注入 Mock/Fake 后端，严禁在生产源码写死假视频数据）。

## 3. 交互、渲染与焦点契约（Interaction & Focus Contract）
1. **网格焦点滚动契约**：
   - `TvFocusable` 获焦时（非禁用滚动场景）或 `_TvGroupTraversalPolicy.inDirection` 成功转移焦点后，自动调用 `Scrollable.ensureVisible` 将获焦卡片平稳滚入可视安全区。
   - `_TvGroupTraversalPolicy.inDirection` 在当前已构建节点中找不到下一个方向候选时，若所属方向存在可继续滚动的垂直 `Scrollable`，则驱动其滚动步进并等待下一帧重新定位焦点至新构建出的卡片，杜绝停滞。
   - 所有网格页面（含 `TvHistoryTab`、`TvFavoritesTab`、`TvLiveScreen`、`TvBangumiScreen`、`TvSearchScreen`）配置 `cacheExtent >= 720` 并持有独立 `ScrollController`。
2. **播放组原子加载契约**：
   - 单次播放请求 `TvMediaGroupRequest` 原子绑定 `ownerId`、`playEpoch`、`videoUrl`、`audioUrl`、`headers`、`startPosition`、`volume`（默认 `100.0`）、`autoPlay`、`isLive`、`fit`。
   - **音量契约**：每次成功挂载或抢占激活任意合法播放组时，底层音量强制恢复为请求的 `volume`（默认 `100.0`），彻底杜绝上一页面退出时的静音（`volume=0`）泄漏至后续页面。
   - **首帧封面契约**：切流瞬间立即复位 `isFirstFrameRendered = false` 并显示封面；Android Media3 原生回调 `onRenderedFirstFrame()`（或进入稳定播放位置推进兜底）后确定性置 `isFirstFrameRendered = true` 掀开封面。
   - **单权威状态源**：`RecommendPlayerNotifier` 与 `PopularPlayerNotifier` 的 `pauseAndStopAudio()` 同步复位本地播放标志，不再因陈旧 `state.isPlaying == true` 阻塞 `resumePlayback()`。

## 4. 互斥、并发原子性与清理机制（Cancellation & Teardown）
1. **单通道互斥队列与 Epoch 淘汰**：
   - `GlobalPlayerManager` 对 `claimPlayer`、`mountMedia`、`activateSession`、`releasePlayer`、`prepareForSwitch`、`stopAudio` 全部通过串行互斥锁序列化执行，配合单调递增 `_latestIntentEpoch`。
   - 任何过时 `epoch` 的网络拉流或挂载回调不得写入底层播放器，也不得暂停/静音后来者。
   - `releasePlayer(ownerId)` / `stopAudio(ownerId)` 仅在 `activeOwnerId == ownerId` 时允许执行，防止旧页面 `dispose` 误杀新页面音轨。
2. **原生层清理**：
   - 退出全屏或切至非视频页隐藏原生 `SurfaceView`（`View.GONE`），退出应用时在 `onDestroy` 释放 `ExoPlayer` 与 `SurfaceView`。
