# SPEC-004: TV 性能调优、纯 Dpad 架构、系统输入法、居中锚定滚动与分块滑移契约

> **文档标识**：`SPEC-004-TV-OPTIMIZATION-AND-INTERACTION-V4`  
> **生效模块**：`main.dart`, `TvFocusTracker`, `TvImage`, `TvSearchScreen`, `MainActivity.kt`, `TvMainShell`, `TvRecommendRail`, `TvPopularRail`, `ChannelRepository`, `ChannelNotifier`, `TvChannelScreen`, `TvBangumiScreen`, `TvUserScreen`, `TvSectionPagingView`, `TvRecommendControlOverlay`  
> **遵循规范**：`AGENTS.md` 第 6 节（需求工程、交互契约与作用域边界规范）

---

## 1. 痛点定位与根本原因分析

### 痛点 1：Debug 连接电视程序特别卡顿
* **根因**：
  1. **全局焦点跟踪器 (`TvFocusTracker`) 性能灾难**：在每一个 KeyDown/KeyRepeat 及焦点变动中，无条件执行 `renderBox.localToGlobal(Offset.zero)` 树级矩阵变换计算，且每秒向 ADB 输出上千条高频日志，弱 CPU 电视主线程被彻底阻塞；
  2. **系统音频跨进程通信 (`SystemSound.play`) 掉帧**：每按一次方向键均同步触发 `SystemSound.play(SystemSoundType.click)`，跨 MethodChannel 触发 Android AudioTrack 产生明显卡顿；
  3. **网络大图未作硬件采样解码缓存**：B 站 1080P/4K 封面图片直出，未指定 `cacheWidth` / `cacheHeight`，TV 显存瞬间爆炸，GC 停顿频繁；
  4. **调试遥控器常驻层**：`TvDebugRemoteOverlay` 在物理电视连接调试时依旧常驻，附加了多余的悬浮绘制与手势树。
* **契约与应对**：
  1. 深度优化 `TvFocusTracker`，彻底移除高频 `localToGlobal` 计算，默认仅记录失焦严重告警，杜绝 ADB 日志风暴；
  2. 移除焦点移动时的 `SystemSound.play` 阻塞调用；
  3. 在 `TvNetworkImage` 中统一注入智能 `cacheWidth: 480` / `cacheHeight: 270` 约束，节省 80% 内存与 CPU 解码耗时；
  4. 当检测到外接物理遥控器或大屏环境时，隐藏冗余的触控虚拟调试遥控器。

---

### 痛点 2：业务代码混用原生 Focus 组件导致焦点漂移与双重节点
* **根因**：部分页面（如控制浮层、频道页、导轨）私自手写了原生 `Focus(...)` 包裹 `DpadFocusable`，破坏了 `dpad` 统一遍历与区域边界隔离。
* **契约与应对**：
  1. **彻底清退全工程业务层原生 `Focus(...)`**；
  2. 统一且必须使用 `DpadFocusable` 处理可落焦单元，使用 `DpadRegion` 处理区域与容器边界。

---

### 痛点 3：键盘唤起非系统输入法（误弹自定义虚拟键盘）
* **根因**：搜索界面引入了 `custom_tv_text_field` 第三方库，该库内部私自弹出了应用内绘制的软键盘弹窗（`Dialog(CustomKeyboard)`），而非电视系统原生的软键盘（如 Google Gboard TV、搜狗电视输入法）。
* **契约与应对**：
  1. 彻底移除 `custom_tv_text_field` 依赖与自定义键盘弹窗；
  2. 采用原生 `TextField`，通过 `DpadFocusable` 承载焦点并打通 `cloud.kitasaitamablues.bili_tv/ime` MethodChannel，强制调用 `InputMethodManager.SHOW_FORCED`，100% 弹出电视系统自带输入法。

---

### 痛点 4：Shell 接入界面状态自闭环与大屏背景规范
* **契约与应对**：
  1. **推荐页与热门页**：
     - 进入时卡片 0 声明 `autofocus: true`；
     - 视频起播前统一展示封面图，首帧渲染就绪后平滑淡出过渡到动态视频；
     - 切出 Tab 时自动保存当前视频列表、播放索引、播放进度与预览图；切回时 0ms 恢复播放；
  2. **番剧页**：
     - 当前选中的番剧卡片海报自动作为全屏背景大图展示（通过 `shellBackgroundProvider.notifier.showImage(coverUrl)`）；
  3. **其他页面**：
     - 严格保持 Shell 默认暗色质感背景，杜绝跨 Tab 画面残留。

---

### 痛点 5：上下滚动列表满足“焦点不动，列表动”（居中锚定滚动）
* **契约与应对**：
  1. 建立 TV 端经典的 Center-Locked Scrolling 滚动定位机制：
     - 列表未到达视口中央时，焦点由开头向下移动；
     - 当焦点到达视口垂直居中位置后，**物理屏幕上的焦点光标位置锁定在中间固定不动**，通过 `ScrollController.animateTo` 平滑驱动列表滚动；
     - 滚动到末尾触底后，光标才移向列表底部项。

---

### 痛点 6：分区分频道真实分页与到底加载更多
* **契约与应对**：
  1. 淘汰固定条数的 `ranking/region` 接口，全面升级为 B 站官方真实分页流接口 `/x/web-interface/dynamic/region` (`rid`, `pn`, `ps`)；
  2. 每个细分频道（subChannel）独立维护分页游标 `pn`、视频列表与 `hasMore` 状态，彻底根除“有的多有的少”的数据污染；
  3. 列表滚动到底时，自动触发追加加载下一页。

---

### 痛点 7：个人中心与播放器分块滑移切页容器（`TvSectionPagingView`）
* **契约与应对**：
  1. 构建 `TvSectionPagingView`：承载 `[Section0, Section1, ...]`；
  2. 默认展示 `Section 0`；当焦点在 `Section 0` 底部再按向下键时，触发纵向上移动画平滑切换到 `Section 1`；
  3. 反之，在 `Section 1` 顶部按向上键时，平滑向下回退回到 `Section 0`；
  4. 落地于个人中心（个人信息 -> 历史记录 -> 收藏夹）与播放器推荐抽屉。

---

## 2. 状态机与交互流程

```mermaid
flowchart TD
    A[遥控器进入推荐页/热门页] -->|autofocus| B[首张卡片获得焦点]
    B -->|视频准备中| C[渲染高清封面预览图]
    C -->|首帧渲染完毕| D[淡出封面，无缝播放实时视频]
    D -->|向下移动| E{焦点是否到达视口中央?}
    E -->|未到达| F[焦点在屏幕上向下移动]
    E -->|已到达| G[焦点物理位置居中锁定，列表平滑滚动]
    G -->|触底| H[自动触发 loadMore() 分页拉取]
    D -->|切到番剧页| I[提取当前番剧封面作为全屏背景大图]
    D -->|切回原Tab| J[从缓存提取断点进度与流原点续播]
```
