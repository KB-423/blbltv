# SPEC_MEDIA3_TRANSPARENT_SURFACE_HOST

> **文档标识**：`SPEC-MEDIA3-TRANSPARENT-SURFACE-HOST`
> **生效模块**：`TvPlayerScreen`, `TvLivePlayerScreen`,
> `TvBangumiPlayerScreen`, `TvVideoViewport`, `TvMedia3PlayerManager`
> **关联规范**：`SPEC_MEDIA3_UNIFIED_KERNEL_AND_GRID_SCROLL`,
> `SPEC_PLAYER_LIFECYCLE_AND_WAKELOCK`

---

## 1. 业务目标与触发场景

从直播、频道、历史、收藏或番剧页面进入独立全屏播放器时，视频画面必须由
Android 原生 Media3 `SurfaceView` 正常显示；任何 SDR、HDR10、HLG 与杜比视界内容
都不得出现“有声音但画面全黑”。

触发链路：

1. 用户在直播/频道/历史页面选择视频；
2. 路由进入对应的独立播放器；
3. `GlobalPlayerManager` 挂载 Media3 音视频源并显示原生 SurfaceView；
4. Flutter 只负责透明视频视窗、焦点层与控制浮层。

---

## 2. 严格作用域边界

1. 原生 `SurfaceView` 位于 FlutterView 下层，这是 Media3 统一内核的唯一画面输出层。
2. Flutter 播放器页面不得使用不透明背景覆盖视频视窗区域。
3. 黑色底色只允许由原生播放器容器自身提供；Flutter 侧视频宿主必须透明。
4. HDR 与 SDR 使用同一 Surface 可见性契约，不得仅因 `isHdrSurfaceActive == false`
   就启用不透明背景。
5. 控制栏、页眉、抽屉和 HUD 可以各自使用半透明材质，但不得填满并遮住整个视频区域。

---

## 3. 交互与渲染契约

1. 普通点播、直播与番剧播放器根 `Scaffold` 背景必须始终为 `Colors.transparent`。
2. `TvVideoViewport` 在 Android 原生通道启用时只渲染透明占位层与 HDR 切换提示。
3. Media3 挂载时原生容器负责黑底、视频缩放与 Surface 显隐。
4. 视频未加载时由播放器页面自己的加载/错误状态提供可读内容。
5. 画面容器仍作为第一焦点，控制层显示或隐藏不得改变背景透明度契约。

---

## 4. 互斥与清理机制

1. 退出播放器或切换到非视频页面时，原生 SurfaceView 必须隐藏，避免视频画面残留。
2. Flutter 页面透明不等于原生页面透明：仅当前活跃播放器可保持 Surface 可见。
3. 页面销毁时仍由现有 `TvBackRoot` 与播放器 notifier 停止音频和释放 Surface。

---

## 5. 验收标准

- [ ] 普通点播播放器 SDR 画质有声音且有画面。
- [ ] 直播播放器有声音且有画面。
- [ ] 番剧播放器与 HDR 内容保持有画面。
- [ ] 三个播放器根 Scaffold 的 `backgroundColor` 均为透明。
- [ ] 退出播放器后原生视频 Surface 隐藏，不污染频道/历史页面。
