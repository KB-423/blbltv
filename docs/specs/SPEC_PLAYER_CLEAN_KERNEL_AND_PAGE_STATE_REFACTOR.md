# SPEC-008: 播放器极简高内聚内核重构、页面状态机梳理与个人中心焦点贯通规范

> **规范状态**：已冻结 (APPROVED)  
> **适用版本**：Bili for TV 1.0.0+  
> **关联规范**：SPEC-001 (遥控交互), SPEC-004 (TV 架构优化与零原生 Focus 原则), SPEC-007 (渲染与图片优化)

---

## 1. 业务痛点与技术根因

### 1.1 痛点一：播放器管理层过度设计与屎山代码
* **用户指出的问题**：
  播放器管理层应该只负责纯粹的播放器能力封装（将视频 url 和音频 url 传入并加载，播放调用 play，暂停调用 pause，音视频同步在播放器内部自闭环维护，外部不需要感知）。
  之前的实现中，在 `GlobalPlayerManager` 内部堆叠了大量猜测性会话比对、动态 CDN 校验与修补补丁，破坏了单职责与内聚性。
* **重构原则**：
  1. `GlobalPlayerManager` 仅作为纯粹的 TV 播放器内核驱动封装：
     - `loadMedia({required String videoUrl, String? audioUrl, Duration? startPosition, double speed, bool autoPlay})`：负责底层 MediaCodec 硬解参数与外挂 DASH 音频流配置与装配；
     - `play()`：同时启动音画播放；
     - `pause()`：同时暂停音画播放；
     - `stop()`：同时终止音画播放；
     - `seek(Duration)`：同步定位音视频；
     - `setRate(double)`：同步设置倍速；
  2. 移除所有复杂的页面业务逻辑猜测代码，状态机与业务播放逻辑回归到页面 Notifier 内部独立维护。

### 1.2 痛点二：页面播放状态机混乱导致开屏自动起播后又莫名重复播放
* **根因复盘**：
  1. `homeFeedProvider` 初始化时触发数据加载；
  2. `RecommendPlayerNotifier` 的 `ref.listen(homeFeedProvider)` 触发 `playAt(0)`；
  3. 页面构建完成后，`_RecommendRailCard` 获得初始焦点，触发 `scheduleHoverPlay(index)` 与 `resetIdleTimer()`；
  4. 5 秒倒计时到达后 `enterPurePlayback()` 将左侧列表淡出隐藏并施加 `ExcludeFocus(excluding: true)`；
  5. 各种 Timer 与重复的拉流逻辑交织，未建立单向、确定的生命周期状态机，导致播放中被二次触发。
* **状态机规范**：
  1. 首页推荐视频流状态严格处于以下四种之一：
     `idle` (未就绪) -> `loading` (拉流中) -> `playing` (播放中) -> `paused` (已暂停)；
  2. 仅在冷启动首次拉取推荐列表成功时自动起播第 0 项，一旦开始加载/播放，标记 `hasStartedInitialVideo = true`，后续严禁任何二次自动起播；
  3. `scheduleHoverPlay` 仅当用户**主动按键移动焦点到不同卡片**时才被激活，冷启动卡片 0 自动落焦坚决不触发悬停切播！

### 1.3 痛点三：新增裸 Focus 导致视频栏焦点跳到下两项
* **根因复盘**：
  为捕获菜单键（Menu）而在 `Scaffold.body` 外层包裹了原生 Flutter `Focus(onKeyEvent: ...)`，未设置 `canRequestFocus: false` 与 `skipTraversal: true`，且违反了 `AGENTS.md` **“程序中移除全部 focus 组件，没有我的功能要求不允许主动使用 focus，只允许使用 dpad 组件”** 的铁律。
  当全屏播放器节点在退出纯享卸载时，Flutter 焦点管理器将焦点误派给该不可见的根 `Focus`，后续向下按键通过几何物理距离寻焦，跳过了卡片 0 和卡片 1，直接落焦在卡片 2 上。
* **修复原则**：
  1. 严格遵守零原生裸 `Focus` 原则，移除所有 `body: Focus(...)` 包装；
  2. 遥控器菜单键（Menu）统一通过 `HardwareKeyboard.instance.addHandler` 或 `Dpad.wrap` 提供的全局按键链路处理，绝不引入会夺走 TV 焦点的不可见 Focus 节点。

### 1.4 痛点四：个人中心历史记录、追番焦点无法进入
* **根因复盘**：
  1. `TvUserScreen` 中使用 `TvSectionPagingView` 承载，外层包裹了带有 `verticalEdge: DpadEdgeBehavior.stop` 的 `DpadRegion`；
  2. 分类标签栏（历史、收藏、追番）直接属于外层 Region，而下方的 `TvHistoryTab` / `TvBangumiTab` 内部又包裹了独立的嵌套 `DpadRegion`；
  3. 根据 `dpad` 库的规则，嵌套 Region 内部的 FocusNode 会被外层 Region 的 `focusNodes` 剔除；
  4. 当焦点在分类标签栏按向下键时，外层 Region 判定向下方向无自身管理的子节点，由于 `verticalEdge: stop`，直接吞噬了向下事件并死锁，导致遥控器根本无法下移进入历史或追番卡片网格！
* **修复原则**：
  1. 消除外层人为设置的死锁 `verticalEdge: stop`；
  2. 将分类标签栏与资产内容网格的纵向边界设置为 `DpadEdgeBehavior.leave`，允许焦点自上而下自如穿越；
  3. 当焦点在历史/追番卡片的第一行按向上键时，自然交接回上方的分类标签栏；在分类标签栏按向下键时，自然落入内容卡片第 0 项；
  4. 历史记录、追番与收藏的每个卡片项统一配备发光高亮与缩放反馈，确保大屏焦点清晰可见。

---

## 2. 核心架构与交互契约

### 2.1 极简播放器内核 (`GlobalPlayerManager`)
```dart
class GlobalPlayerManager extends Notifier<GlobalPlayerKernelState> {
  // 1. 核心媒体装配
  Future<void> loadMedia({
    required String videoUrl,
    String? audioUrl,
    Duration startPosition = Duration.zero,
    double speed = 1.0,
    bool autoPlay = true,
  });

  // 2. 纯粹播放控制 (音视频原子化同步)
  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> seek(Duration position);
  Future<void> setRate(double rate);
}
```

### 2.2 推荐页单向状态流与生命周期
```mermaid
stateDiagram-v2
    [*] --> Idle: 应用启动
    Idle --> LoadingVideo: 首次推荐列表就绪 / playAt(0)
    LoadingVideo --> Playing: 拉流成功 & loadMedia(autoPlay)
    Playing --> PurePlayback: 5 秒无按键操作 (自动纯享)
    PurePlayback --> Playing: 用户按返回键/方向键 (唤出导轨)
    Playing --> HoverPending: 遥控器主动移动焦点至卡片 N
    HoverPending --> LoadingVideo: 悬停满 3 秒 / 用户按 OK
    HoverPending --> Playing: 焦点移走 (取消悬停)
```

### 2.3 个人中心焦点链路
```mermaid
flowchart TD
    Header["用户信息栏 (退出登录按钮)"]
    TabRow["分类标签栏 (观看历史 | 我的收藏 | 我的追番)"]
    Grid["资产网格列表 (历史卡片 / 追番海报)"]

    Header -->|Down| TabRow
    TabRow -->|Up| Header
    TabRow -->|Down| Grid
    Grid -->|Up (首行)| TabRow
    Grid -->|Left/Right/Down| Grid
```

---

## 3. 验收标准
1. 打开应用，首个视频平滑起播，等待任意时长均不再发生重头重播；
2. 退出全屏纯享时，焦点稳稳停留在当前播放的卡片上，绝不跳到下两个；
3. 个人中心内，遥控器可以畅通无阻地在标签栏与历史记录、追番网格之间上下移动并选中起播。
