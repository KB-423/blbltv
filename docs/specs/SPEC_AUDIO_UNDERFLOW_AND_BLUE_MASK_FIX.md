# SPEC: 小米电视 AudioTrack err -11 饿死死循环、日志刷屏与 60fps 重绘风暴根治规范 (Audio Underflow, Native Log Flood & Rebuild Storm Elimination)

> **编号**：SPEC-005  
> **状态**：已落地并全量验证 (Implemented & Verified)  
> **涉及模块**：`TvLogService`、`TvPlayerEngineHelper`、`GlobalPlayerManager`、`TvRecommendRail`、`TvHomeScreen`、`TvPopularScreen`、`TvPopularRail`、`GlobalTvVideoSurface`、`TvFocusTracker`、`main.dart`

---

## 1. 业务目标与问题现象

在小米等实体 Android TV 设备（MIUI/HyperOS TV ROM）上联调测试时，发现三大核心故障：
1. **推荐视频流蓝色遮罩异常**：进入推荐首页或纯享模式时，推荐视频流卡片周围或全屏浮层出现不符合 TV 规范的刺眼蓝色阴影/遮罩，破坏暗色 10-foot UI 体验。
2. **底层 AudioTrack 日志狂暴刷屏 (150+行/秒)**：
   ```log
   I/AudioTrack(12866): [XIAOMI]{ 3785}[processAudioBuffer][2776] processAudioBuffer(539): obtainBuffer(862) returned 882 = 862 + 20 err 0
   I/AudioTrack(12866): [XIAOMI]{ 3785}[processAudioBuffer][2776] processAudioBuffer(539): obtainBuffer(882) returned 20 = 20 + 0 err 0
   I/AudioTrack(12866): [XIAOMI]{ 3785}[processAudioBuffer][2776] processAudioBuffer(539): obtainBuffer(862) returned 0 = 0 + 0 err -11
   ```
   该日志在音频播放期间持续以数百行/秒频率输出，打满 Android `logd` 与 ADB IPC 管道，导致电视 CPU 占用飙升。
3. **大屏操作严重掉帧卡顿与切页失焦卡死**：
   - 界面按遥控器反应迟钝，丢帧严重；
   - 播放中按 OK 重播出现音画不同步；
   - 推荐与热门来回切换后焦点丢失（`primaryFocus == null`），遥控器失灵仿佛“卡死”。

---

## 2. 根因剖析 (Root Cause Analysis)

### 2.1 蓝色遮罩成因
1. **全局主题污染**：`lib/main.dart` 中的 `DpadThemeData` 曾配置了 `DpadGlowEffect(color: Color(0x4000AEEC), blurRadius: 20.0)`。`0x00AEEC` 为 B 站青蓝色，`DpadGlowEffect` 强制将 alpha 设置为 `opacity=0.55`，形成高饱和度大范围蓝色光晕。
2. **全屏快捷监听节点未清空特效**：`TvHomeScreen` 与 `TvPopularScreen` 中的全屏快捷捕获节点 `_playerFocusNode` 未配置 `effects: const []`，获焦时被全局主题施加了全屏微光。
3. **卡片未自闭环构建**：`_RecommendRailCard` 之前未提供完整的 `builder: (context, state, child)` 自定义渲染，而是依赖了全局 DpadTheme。

### 2.2 小米 AudioTrack processAudioBuffer(539) 原生日志刷屏成因
1. **小米 MIUI/HyperOS TV ROM 硬编码 ALOGI**：
   在 `frameworks/av/.../AudioTrack.cpp` 的 `processAudioBuffer(539)` 内部，小米 ROM 工程师加入了无条件打印的 `ALOGI`：
   `ALOGI("[XIAOMI]{ %d}[processAudioBuffer][%d] processAudioBuffer(539): obtainBuffer(%d) returned ... err %d")`
   即便 `err == 0`（成功获取缓冲区），它也每 10ms 打印 3 行！
2. **OpenSL ES 回调模式触发**：
   `ao=opensles` 驱动底层采用回调模式启动 `AudioTrackThread`，该线程不断执行 `processAudioBuffer`，导致日志如洪水般冲击系统。
3. **日志级别为 INFO (Level 4)**：
   Android 默认最低日志级别为 `INFO`，因此该日志 100% 进入系统日志管道。

### 2.3 60fps 全屏重绘风暴 (导致卡顿的核心元凶)
1. **底层 position 高频派发**：
   `player.stream.position` 每秒触发 30~60 次。
2. **无作用域全量 watch 导致雪崩**：
   - `TvHomeScreen`、`TvPopularScreen` 使用 `ref.watch(recommendPlayerProvider)`；
   - `TvRecommendRail`、`TvPopularRail` 使用 `ref.watch(recommendPlayerProvider)`；
   - `GlobalTvVideoSurface` 使用 `ref.watch(globalPlayerManagerProvider)`；
   - `global_player_manager` 内部还在不断做 `state = state.copyWith(position: pos)`。
3. **灾难性性能后果**：
   每次 `position` 微小推进，整个大屏根页面、全局视频纹理、左侧导轨以及所有视频卡片全部被触发 `build()`！在 1.5GB 内存、单核算力羸弱的 Android TV SOC 上，Dart UI 线程负载 100%，引发灾难性掉帧。

### 2.4 重播音画不同步与切页失焦成因
1. **音画提前起跑竞态**：
   原逻辑使用 `p.open(Media(...), play: true)`，视频流直接起播，而外部 DASH 音频流通过 `audio-files` 异步加载存在网络与握手延迟，导致视频时钟跑在前面，音频时钟在后，造成 300ms+ 音画不同步。
2. **切页路由销毁导致 primaryFocus == null**：
   切页时旧 Tab 节点被卸载，Flutter 系统将主焦点重置为 `null`，无任何兜底恢复逻辑，导致遥控器按键无法消费。

---

## 3. 架构规范与修复方案 (Architecture & Interaction Contracts)

### 3.1 视觉与焦点特效契约
1. **全局白光漫反射**：
   `lib/main.dart` 统一配置为纯净白光漫反射 `DpadGlowEffect(color: Color(0x35FFFFFF), blurRadius: 16.0)`，根绝色彩污染。
2. **全屏快捷监听节点彻底净化**：
   所有用于全屏遥控器快捷拦截的 `DpadFocusable`（如 `_playerFocusNode`）**必须严格指定 `effects: const []`**。
3. **卡片视觉统一规范 (White Focus + Pink Active)**：
   `_RecommendRailCard` 统一采用 `builder: (context, state, child)` 机制：
   - 获焦时 (`isFocused`)：纯白高亮边框 (2.0px)、白色微光阴影 (`blurRadius: 16, spreadRadius: 1`)、`AnimatedScale(1.04)`；
   - 播放时 (`isPlaying`)：B 站经典粉红边框 (`TvTheme.biliPink`, 1.5px)、粉红背景微透 (`0.16`)、粉红光晕。

### 3.2 抑制底层 Native 日志与驱动双重保障
1. **原生 `liblog.so` 日志门限提升 (Level 5 / WARN)**：
   在 `TvLogService.init()` 启动时，通过 `dart:ffi` 动态加载 Android `liblog.so` 并调用 `__android_log_set_minimum_priority(5)`。将整个进程的原生日志最低过滤门限设为 `WARN`，从根源将底层 OpenSL ES 驱动的 `I/AudioTrack` (Level 4 INFO) 彻底丢弃，零 IPC 开销、零 CPU 占用。
2. **音频输出驱动严格固定为 `ao=opensles` (纯 C 原生驱动)**：
   在 `TvPlayerEngineHelper.configurePlatformProperties` 中配置 `ao: opensles`。
   - **血泪教训**：切勿使用 `ao=audiotrack`！在小米 Android 14 (HyperOS) 上，Java `AudioTrack` 走厂商专属 `tv.audio` JNI 实现，在每次写入前频繁读取 `persist.xiaomi.dynamic.log` 系统属性。由于 Android 14 严格的 SELinux 策略，非特权普通 App 访问该属性会被强制拒绝，导致 Bionic `libc` 以 `WARN` 级别每秒喷出数千条 `W/libc: Access denied finding property "persist.xiaomi.dynamic.log"` 进而打崩 IDE 与电视。
   - **纯 C 方案优势**：`ao=opensles` 使用 OpenSL ES，完全绕过小米 Java `tv.audio` 拦截器与属性查询；配合 `__android_log_set_minimum_priority(5)`，彻底实现 0 条 `I/AudioTrack` 和 0 条 `W/libc`！

### 3.3 终结 60fps 重绘风暴：精细化 Riverpod `.select(...)` 契约
1. **GlobalPlayerManager 节流**：
   移除无意义的高频 `position` 状态广播，仅在秒级边界或首帧渲染时更新内核状态。
2. **Notifier position 1Hz 节流**：
   `RecommendPlayerNotifier` 与 `PopularPlayerNotifier` 在 `!state.showControls`（控制栏未展开）时，限制 `position` 最多每秒更新 1 次；仅在展开进度条时放开平滑更新。
3. **全页面全量启用 `.select(...)`**：
   - `TvHomeScreen`：仅 select `isPurePlayback`, `showControls`, `currentVideo`, `currentIndex`；
   - `TvRecommendRail`：仅 select `currentIndex`；
   - `GlobalTvVideoSurface`：仅 select `activeSession`, `isFirstFrameRendered`, `error`, `activeOwnerId`, `snapshotBytes`；
   - `TvPopularScreen` / `TvPopularRail`：同理严格 select。
   **彻底使后台播放与导轨浏览时的 UI 重绘次数从 60次/秒 骤降至 0次/秒！**

### 3.4 音画时钟严格对齐 (Pre-Pause Synchronization)
在 `GlobalPlayerManager.activateSession` 中重构拉流时序：
1. `await p.open(Media(...), play: false);` —— **必须以暂停状态打开主视频流**；
2. 配置 `audio-files` 挂载独立 DASH 音轨并执行 `p.setAudioTrack(AudioTrack.auto())`；
3. 还原播放倍速；
4. **统一起播**：`if (autoPlay) await p.play();`。
确保视频与音频解码器在相同起始 PTS 处装配完毕后同时起跑，彻底消除重播或首播时的音画不同步问题。

### 3.5 全局失焦按键自愈机制 (Lost-Focus Self-Healing)
在 `TvFocusTracker` 挂接的 `_onKeyEvent` 中增加兜底守卫：
- 当用户在遥控器上按下任意物理按键时，检测当前 `FocusManager.instance.primaryFocus == null`；
- 若失焦，立即通过 `lostFocusRecoverCallback` 唤醒顶部导航栏选中 Tab（`navRailFocusServiceProvider.focusSelected()`）；
- 彻底根除切页、弹窗关闭后因焦点脱轨导致的“应用卡死”现象。

---

## 4. 验证标准

1. `dart analyze lib/`：0 错误，0 警告。
2. `flutter test`：全量 95 个测试用例 100% 通过。
3. 小米电视真机验证：
   - 彻底告别 `I/AudioTrack ... processAudioBuffer(539)` 刷屏；
   - 视频播放时 UI 重绘归零，遥控器操作行云流水；
   - 按 OK 重播音画绝对同步；
   - 推荐与热门来回切换无卡死、无焦点丢失、底图无泄漏。
