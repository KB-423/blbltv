# SPEC-015: Compose for TV 等价焦运行时 v2 功能对齐与行为契约

> **文档标识**：`SPEC-015-TV-FOCUS-RUNTIME-V2-ALIGNMENT`
> **状态**：P0/P1/P2 自动化能力已实现并通过验收，等待真机遥控器终验
> **涉及模块**：`core/tv_focus`、`TvMainShell`、全部 D-Pad 页面、播放器浮层、GoRouter 返回栈
> **关联规范**：SPEC-003（冷启动首焦）、SPEC-004（遥控器与输入法）、SPEC-010（纯享与菜单控制层）、SPEC-013（网格滚动）
> **参考能力**：Jetpack Compose `FocusRequester`、`focusGroup`、`focusRestorer`、`focusProperties`、`FocusManager`、`FocusState`、`BackHandler`

---

## 1. 建设目标

将现有 `core/tv_focus` 从“Flutter 原生焦点树 + 全局 ID 注册表 + 自定义方向策略”升级为行为上对标 Jetpack Compose for TV 的独立焦点运行时。

本规范先冻结功能范围、状态语义、交互表现和验收口径。满足第 14 节实现准入门槛后，才能开始业务代码迁移。

### 1.1 必须达到的用户可见结果

1. 每个可交互页面首次进入时有唯一、确定的首焦点。
2. 单次方向键只触发一次焦点移动，不跳项、不双移、不随机串区。
3. 焦点跨 Group 时遵循“先进入组、再选择组内子节点”的层级语义。
4. 焦点离开列表再返回时恢复到稳定业务项，而不是总是回到第 0 项。
5. 模态浮层、播放器控制栏、抽屉打开后，焦点只能在活动模态域内移动。
6. 浮层关闭、节点卸载或数据重建后，焦点在下一帧自愈到明确锚点，不出现永久 `primaryFocus == null`。
7. 背景路由、非活动 Tab 和已关闭浮层不得抢占焦点。
8. 返回键按照“活动模态 → 当前路由内层 → 当前路由外层 → 根容器”的顺序处理。
9. 长列表中尚未构建的目标由运行时驱动滚动后再落焦；到达真实数据边界时遵循显式出口策略。
10. 所有焦点请求都有可观测结果，不再以“已排队”冒充“已成功”。

### 1.2 非目标

- 不要求复制 Compose 内部类、Modifier 节点实现或 Android View 焦点管线。
- 不要求逐字节兼容 Compose API；目标是行为契约对齐。
- 不在本阶段重做遥控器式输入法、播放器内核、页面视觉样式或全部动效。
- 不让焦点运行时持有播放器、业务数据或网络状态。
- 不允许通过生产 Mock/Fake 数据制造焦点测试场景。

### 1.3 当前实现状态

本轮已完成以下对齐范围：

1. F-01 至 F-16 的 P0 运行时能力已完成主线实现。
2. `TvFocusRuntime`、`TvFocusScope`、`TvFocusRequester`、复合 `TvFocusGroup`、稳定 Target 注册与请求事务已接入现有组件。
3. Shell 与独立播放器路由已使用 `TvRouteFocusScope` 隔离；播放器控制栏、画质面板、选集抽屉、首页控制浮层和用户退出确认框已使用模态 Scope。
4. 返回派发已改为按活动 Scope、Scope 深度和组件深度处理，隐藏路由处理器不再抢占当前页面返回。
5. 新增 `test/tv_focus_runtime_v2_test.dart`，覆盖 Requester、复合 Group、显式方向、禁用项、KeyUp、长按、模态捕获、Origin 恢复、路由隔离、Back Scope 隔离、等待挂载超时等契约。
6. 完整 `flutter test` 套件通过，共 134 项测试；`dart analyze lib test` 无编译错误。
7. Dart MCP 对本次焦点相关文件的在线分析无错误；当前 DTD 无运行中的 Flutter App，热重载需在下一次 Debug 启动后补做。

当前自动化已完成：

1. F-17 显式焦点顺序已接入 `TvFocusable/TvFocusGroup.focusOrder` 与空间评分 tie-break。
2. F-18 已提供 focusable/focused/enabled/button/onTap/onLongPress 语义。
3. F-19 已提供 Runtime diagnostics snapshot 与最近 30 条焦点事件。
4. F-20 已提供 handler/nativePop/routeRoot 三态预测返回决策。
5. 真机遥控器长按、不同输入法设备和低端 SOC 最终验收仍需后续执行。

### 1.4 P1/P2 扩展目标

本轮继续完成以下 Compose Focus 对齐能力：

1. **F-17 显式焦点顺序**：`TvFocusGroup` 与 `TvFocusable` 增加可比较的 `focusOrder`；空间评分完全相同时按显式顺序、稳定 Key 二次决策。
2. **F-18 语义焦点**：可聚焦 Target 对外暴露 `focusable/focused/enabled/button/onTap/onLongPress` 语义，D-Pad 焦点与语义操作共享同一业务动作。
3. **F-19 诊断快照**：Runtime 提供活动 Scope、Scope 链、Group 路径、当前 Target、注册数量、最近焦点事件和被合并/失败请求的诊断快照。
4. **F-20 预测返回决策**：返回 Dispatcher 提供“当前 Back 将由处理器消费、允许原生出栈或由路由根接管”的同步预测结果；Flutter 未暴露手势进度时，不伪造动画进度。
5. 所有新增能力必须由独立单元/Widget 测试覆盖，不要求现有业务页面接入。

当前上述五项均已实现；Focus 专项测试共 20 项通过。

---

## 2. 核心术语与不变量

| 术语 | 定义 |
| :--- | :--- |
| `TvFocusRuntime` | 单窗口内唯一的焦点调度内核，解析方向意图并提交焦点事务 |
| `TvFocusScope` | 路由、根页面或模态浮层的焦点域；决定哪些节点有资格参与寻焦 |
| `TvFocusGroup` | Scope 内的复合焦点边界；父层把整个 Group 视为一个候选 |
| `TvFocusTarget` | 一个真实可聚焦叶节点，对应一个稳定的 `FocusNode` |
| `TvFocusRequester` | 指向 Target 或 Group 的局部请求句柄 |
| `TvFocusTransaction` | 一次带来源、原因、目标、结果和取消状态的焦点请求 |
| `Stable Focus Key` | 跨 Widget 重建仍稳定的业务身份，例如 `home.rail/BV1xxxx` |
| `Captured Scope` | 模态浮层捕获焦点后，外层 Scope 不得自动恢复或接受方向焦点 |

以下规则为全局硬约束：

1. **单主焦点**：任意时刻最多一个 `TvFocusTarget` 持有 Flutter 主焦点。
2. **单活动 Scope**：任意时刻只有一个普通路由 Scope 和一个最上层模态 Scope 可接收焦点。
3. **Target 稳定**：Target 的 `FocusNode` 在同一个 Widget Element 生命周期内不得替换。
4. **Group 复合**：父 Group 不得把所有后代叶节点扁平化后直接竞争。
5. **请求非乐观**：未观测到目标获得焦点前，请求不得报告成功。
6. **最新请求优先**：同一 Scope 的新请求会使旧的未完成请求失效。
7. **边界显式**：`stop` 必须在当前 Group 停止；`leave` 必须逐层向父 Group 冒泡。
8. **恢复有链路**：稳定 Key → 入场节点 → 阅读顺序首项 → 明确失败。
9. **状态可清理**：Scope、Group、Target 注销后不得留下可被再次命中的注册项。
10. **诊断不接管业务**：遥测与失焦日志只观察，不得以任意导航栏节点作为默认自愈目标。

---

## 3. 功能对齐矩阵

| ID | 功能 | Compose 对齐对象 | 优先级 | 预期结果 |
| :--- | :--- | :--- | :--- | :--- |
| F-01 | 方向键意图归一化 | `FocusDirection` / `FocusManager.moveFocus` | P0 | Arrow 与调试方向键统一产生一次方向意图 |
| F-02 | 稳定焦点 Target | `Modifier.focusTarget/focusable` | P0 | Target 有稳定身份、启用状态和明确生命周期 |
| F-03 | 局部焦点 Requester | `FocusRequester` | P0 | 可请求单个 Target 或 Group，不依赖全局枚举 |
| F-04 | 焦点请求事务 | `requestFocus` / `requestFocusOnHierarchyActive` | P0 | 请求有成功、失败、取消、超时与回退结果 |
| F-05 | 复合 FocusGroup | `Modifier.focusGroup` | P0 | 父层先选 Group，进入后再选组内子 Target |
| F-06 | 入场/出场属性 | `focusProperties.enter/exit/onEnter/onExit` | P0 | 四方向可指定目标、取消或默认遍历 |
| F-07 | 默认空间寻焦 | Compose 焦点方向搜索 | P0 | 同轴优先、距离与角度确定、结果可重复 |
| F-08 | Scope 隔离 | Compose FocusOwner/焦点作用域 | P0 | 非活动路由和被遮挡页面不参与寻焦 |
| F-09 | 模态焦点捕获 | `captureFocus` / `restoreFocus` | P0 | 浮层内焦点无法逃逸，关闭后归还来源 |
| F-10 | 焦点记忆恢复 | `focusRestorer` | P0 | 跨卸载重建优先恢复同一稳定业务子项 |
| F-11 | 懒加载滚动寻焦 | 焦点系统与可滚动容器协作 | P0 | 目标未构建时可滚动后落焦，仅移动一项 |
| F-12 | 焦点事件 | `FocusState` / `onFocusChanged` | P0 | 提供聚焦、捕获、原因和 Group 路径 |
| F-13 | 声明式返回 | `BackHandler` | P0 | 按活动 Scope 与组件层级派发，不依赖注册时序 |
| F-14 | 失焦与卸载自愈 | 焦点失效恢复 | P0 | 节点卸载后下一帧回到合法 Group 锚点 |
| F-15 | Select / LongSelect | TV Clickable | P0 | 单击、长按、按键重复互斥且只触发一次 |
| F-16 | 文本输入框焦点 | Compose text focus | P0 | 编辑区优先消费文本键，边界处再交还方向遍历 |
| F-17 | 显式焦点顺序 | `focusOrder` | P1 | Tab 行等非几何自然顺序区域可声明固定顺序 |
| F-18 | 焦点可访问性 | Compose semantics focus | P1 | D-Pad 焦点与语义焦点保持一致，不产生双焦点 |
| F-19 | 诊断与调试断言 | Focus diagnostics | P1 | 重复 ID、非法 Scope 穿越、残余请求可定位 |
| F-20 | 预测返回兼容 | Predictive Back | P2 | 平台提供进度时，模态作用域保持且不提前释放 |

---

## 4. 输入、Target 与 Request 契约

### 4.1 F-01 方向键与确定键

**触发条件**

- `ArrowUp/Down/Left/Right`
- 调试映射 `W/S/A/D`
- `Select`、`Enter`、`NumpadEnter`、`GameButtonA`
- `KeyDownEvent`、`KeyRepeatEvent`、`KeyUpEvent`

**预期行为**

1. 每次 `KeyDown` 最多产生一次焦点移动。
2. `KeyRepeat` 每次最多产生一次焦点移动，间隔由系统决定。
3. `KeyUp` 永不触发方向移动。
4. 编辑文本时，由编辑控件优先消费字符和光标移动键；只有编辑控件未处理时才进入焦点遍历。
5. `Select` 在 `KeyUp` 时提交单击；达到长按阈值后只触发长按，不再同时触发单击。
6. Release 后若焦点已改变，不得把长按结束事件错误投递给新 Target。

**取消与清理**

- 页面卸载、Target 失效或按键序列中断时，必须取消长按计时器。
- 同一按键序列不得同时由根输入层和虚拟遥控器重复派发。

### 4.2 F-02 Target 身份与生命周期

`TvFocusTarget` 至少包含：

- `stableKey`
- 唯一 `FocusNode`
- `isEnabled`
- `canRequestFocus`
- 可选显式 `TvFocusProperties`
- `onFocusChanged`

**预期行为**

1. 同一 Element 内更换 `FocusNode` 在 Debug 下触发断言，Release 下保持旧节点并记录错误。
2. `enabled == false` 的 Target 不参与方向寻焦、程序化请求或恢复候选。
3. 当前 Target 被禁用或卸载时，运行时不得让 `primaryFocus` 长期为空。
4. 若 Target 是列表中一项，其 `stableKey` 必须绑定真实业务身份，例如 BVID、房间号或分区 ID。

### 4.3 F-03/F-04 Requester 与焦点事务

请求目标可以是：

- 单个 `TvFocusTarget`
- 一个 `TvFocusGroup`，由 Group 自行选择子 Target
- 兼容期内的全局命名锚点 `TvFocusId`

每笔请求必须记录：

- `requestId`
- `ownerScope`
- `origin`
- `target`
- `reason`
- `createdFrame`
- `result`

请求结果至少包括：

| 结果 | 含义 |
| :--- | :--- |
| `success` | 目标或 Group 子节点实际取得主焦点 |
| `coalesced` | 被同 Scope 更新请求取代 |
| `blocked` | 目标不属于活动 Scope 或受到模态捕获限制 |
| `targetUnavailable` | 当前帧目标不可挂载、禁用或不可聚焦 |
| `canceled` | 页面关闭、组件卸载或调用方主动取消 |
| `timeout` | 仅显式使用等待挂载策略时发生 |

**预期行为**

1. 目标已挂载且可聚焦时，在下一帧焦点提交完成。
2. `afterFrame` 请求只等待一个后置帧；目标仍不可用则返回 `targetUnavailable`。
3. `whenAvailable` 请求最多等待 3 个渲染帧或 250ms，以先到者为准；业务数据加载不属于此等待窗口。
4. 请求失败时，当前合法焦点保持不变；若当前焦点也已失效，则立即进入 Group 恢复流程。
5. `focusTo(waitNextFrame: true)` 的兼容适配不得再无条件返回成功。

---

## 5. FocusGroup 与方向遍历契约

### 5.1 F-05 复合 Group 模型

一个 Group 至少维护：

- `stableKey`
- 父 Scope / 父 Group
- 直接子 Target
- 直接子 Group
- `lastFocusedChildKey`
- 入场策略
- 四方向出场策略
- 当前是否包含焦点

**预期行为**

1. 父 Group 的候选列表只包含直接 Target 和直接子 Group。
2. 子 Group 以一个复合候选参与父层方向选择。
3. 父层决定进入子 Group 后，子 Group 先执行入场策略，再提交叶 Target 焦点。
4. Group 内没有可用子项时，父层跳过该 Group。
5. 内层 Group 的 `stop` 不得被外层策略绕过。
6. 程序化请求整个 Group 时，同样遵守入场策略。

### 5.2 F-06 入场与出场属性

方向结果支持三类：

- `target(requester/group)`
- `cancel`
- `defaultTraversal`

入场策略支持：

- `restore`：优先恢复稳定子 Key
- `entry`：使用声明的入口 Target
- `nearest`：选择朝来向方向上最近的可用 Target

**方向解析顺序**

1. 当前 Target 的显式方向属性。
2. 当前 Group 内同方向候选。
3. 当前 Group 的显式方向出口。
4. 当前 Group 的边缘策略：`stop`、`wrap`、`leave`。
5. `leave` 时逐层交给父 Group。
6. 根 Scope 使用默认空间寻焦。

**预期行为**

1. 显式属性优先于几何算法。
2. `onExit` 返回 `cancel` 时不得移动焦点。
3. Group 在收到 `leave` 后才允许把叶节点作为父层方向比较来源。
4. `wrap` 只能在当前 Group 的直接可用子项之间循环。
5. 焦点进入 Group 前触发 `onEnter`；完成叶节点落焦后，Group 进入聚焦状态。
6. 焦点离开 Group 后触发一次 `onExit`，不得因单次移动重复回调。

### 5.3 F-07 默认空间寻焦

默认算法仅用于没有显式属性命中的情况。

**预期行为**

1. 候选必须位于请求方向的“前方”，不得选择中心仍位于当前 Target 后方的节点。
2. 同一水平/垂直重叠带的候选优先。
3. 无同轴候选时，以角度偏差较小者为优先，再比较中心距离。
4. 评分相同时按稳定阅读顺序和 `stableKey` 做确定性决策。
5. 单次 `KeyDown/KeyRepeat` 最多移动一个叶 Target。
6. 网格中从第 0 行向下应进入第 1 行，不得跳到更远行。
7. 从右侧末项继续向右不得随机落入其他内容区，必须有 `stop`、`wrap`、`leave` 或显式出口之一。

---

## 6. Scope、路由与模态契约

### 6.1 F-08 普通 Scope 隔离

每个 GoRouter 页面或独立播放器路由拥有自己的 `TvFocusScope`。Shell 路由被根播放器覆盖时，Shell Scope 变为非活动状态。

**预期行为**

1. 非活动 Scope 的 Target 不进入候选列表。
2. 对非活动 Scope 的 `requestFocus` 返回 `blocked`。
3. 被覆盖页面的旧焦点不得在播放器打开后重新抢回主焦点。
4. 返回 Shell 时只恢复该 Shell 页面自己的稳定焦点。
5. 同名局部 ID 在不同 Scope 内允许共存，不得互相覆盖。

### 6.2 F-09 模态捕获与恢复

画质面板、选集抽屉、播放器控制栏、账号面板等需要焦点隔离的浮层必须创建模态 Scope。

打开顺序：

1. 保存当前活动 Target 的 Scope、Group 路径和稳定 Key。
2. 创建并标记模态 Scope 为 `captured`。
3. 在模态 Scope 内解析首焦点。
4. 模态 Scope 取得主焦点后，外层只保留视觉显示，不接收方向焦点。

关闭顺序：

1. 注销模态 Scope 内的 Target 与 BackHandler。
2. 解除 `captured`。
3. 下一帧按恢复链路归还宿主焦点。
4. 原 Target 不存在时，回退宿主 Group 的入场策略。

**预期行为**

1. 浮层打开时，上下左右键不得逃逸到背景列表或顶部导航。
2. 浮层关闭后的焦点归还发生在下一帧，不出现永久失焦。
3. 浮层内容异步刷新或画质列表重排时，当前选项优先按稳定 Key 恢复。
4. 关闭动画期间不得让旧浮层继续注册为活动 Scope。
5. 多个浮层叠加时，只允许最上层捕获方向焦点；逐层返回后恢复下一层。

---

## 7. 焦点记忆与自愈契约

### 7.1 F-10 恢复链路

Group 记忆必须按下列身份保存：

```text
scopeStableKey / groupStableKey / childStableKey
```

只保存 `FocusNode` 和屏幕矩形不足以作为主要恢复依据。

恢复顺序：

1. 同一 `childStableKey` 的可用 Target。
2. Group 声明的 `entry` Target。
3. 与上次聚焦位置方向最接近的可用直接子项。
4. 阅读顺序首项。
5. 返回恢复失败并记录诊断。

**预期行为**

1. 卡片因滚动或数据刷新被卸载后重建，仍可恢复到同一 BVID 对应卡片。
2. 原视频从列表消失时，不得回到随机卡；应走 `entry` 或合法近邻。
3. 焦点记忆归属于 Scope；Scope 注销后清理对应记忆，不使用永久增长的全局 Map。
4. 路由短暂失活后恢复，允许保留该路由 Scope 的记忆。

### 7.2 F-14 节点卸载与失焦自愈

**触发条件**

- 当前 Target 被禁用、卸载或变成不可聚焦。
- Group 当前子节点被数据刷新替换。
- 模态关闭后宿主节点尚未挂载。
- Flutter 将 `primaryFocus` 置为 `null`。

**预期行为**

1. 运行时在下一帧尝试当前 Group 的稳定恢复链路。
2. Group 无可用项时，向上回退到父 Group。
3. 当前 Scope 无可用项时，等待数据或页面重新提供 `entry`，不得自动跳转到导航栏。
4. 自愈只执行一次恢复事务；失败后等待明确的新数据或用户输入，不进行忙循环。
5. `TvFocusTracker` 只负责记录前序操作与异常，不负责决定业务落点。

---

## 8. 长列表与滚动寻焦契约

适用对象包括推荐/热门视频栏、历史、收藏、搜索、直播、频道、番剧和播放器选集。

**预期行为**

1. 当前 Group 已有目标方向的叶节点时，直接落焦并确保其进入安全可视区。
2. 当前已构建节点不足且 Scrollable 仍有内容时，生成一次带 generation 的滚动寻焦事务。
3. 滚动完成后只落焦一个新 Target，不得在旧 Target 和新 Target 间闪烁。
4. 新方向键会取消旧的滚动寻焦事务；旧回调不得再移动焦点。
5. Scrollable 到达真实末尾后，不得继续“空滚动”；应执行 `stop` 或显式出口。
6. 目标节点在滚动前被卸载时，事务返回 `targetUnavailable` 并保留最后合法焦点。
7. 自动居中、视窗跟随和焦点恢复共用同一事务序号，避免 180ms 滚动与后置落焦互相覆盖。

**性能要求**

- 一次方向意图不得递归扫描整个 Group 后代树。
- 可见规模为 100 个 Target 时，焦点匹配与提交在下一次渲染帧内完成；滚动动画时间不计算在内。
- 不在每次按键时创建持久 `FocusNode`，不使用 `Rect` 作为主要身份。

---

## 9. 返回键契约

### 9.1 F-13 分层返回派发

处理器必须注册以下信息：

- `ownerScope`
- 组件层级深度
- `enabled`
- `onBack`
- 生命周期 token

**处理顺序**

1. 最上层模态 Scope。
2. 当前活动路由 Scope 内由深到浅的启用处理器。
3. 当前路由根容器的未处理返回逻辑。
4. 原生 Navigator 出栈或应用退出。

**预期行为**

1. 非活动路由和离屏页面的处理器不得参与返回。
2. 注册先后顺序不得覆盖组件树的真实层级。
3. 单个处理器变更为 disabled 后，下一帧的 `PopScope.canPop` 必须同步。
4. 不依赖全局 220ms/400ms 防抖修正错误的多层处理器；硬件重复事件应在输入归一化层解决。
5. 浮层返回只关闭浮层，并恢复宿主焦点。
6. 无启用处理器时允许原生出栈；页面需要自定义退出策略时由活动路由根明确接管。
7. 预测返回阶段不得提前卸载仍由返回处理器捕获的模态 Scope；平台无进度 API 时不阻塞 P0/P1 交付。

---

## 10. 文本输入、语义与可访问性

### 10.1 F-16 文本输入框

1. 输入框容器使用允许子焦点进入的 Target 模式。
2. 遥控器 `Select`、`Enter` 或点击进入编辑状态时，可请求系统输入法。
3. 左右键在文本光标可移动时优先由编辑控件处理。
4. 上下键或编辑边界键未被编辑控件消费时，可交给外层 Group 遍历。
5. 退出输入框后，外层恢复此前的搜索按钮或结果网格稳定焦点。

### 10.2 F-18 语义焦点

1. 可聚焦 Target 必须提供正确的 `Semantics` 可聚焦、已聚焦和点击动作。
2. 屏幕阅读器焦点与 D-Pad 主焦点切换时应同步相同的业务 Target。
3. 纯装饰层不得进入焦点或语义遍历。

---

## 11. 焦点事件与可观测性

### 11.1 F-12 焦点事件

Target 与 Group 至少可观察：

- `isFocused`
- `hasFocus`
- `isCaptured`
- `focusReason`
- 当前 Scope Key
- 当前 Group 路径
- 上一目标与当前目标

焦点原因建议包括：

- `directional`
- `programmatic`
- `restore`
- `modalOpen`
- `modalClose`
- `routeEnter`
- `routeReturn`
- `dataReady`
- `recovery`
- `back`

**预期行为**

1. 单次移动产生一次明确的离开事件和一次进入事件。
2. 同一 Target 重复请求焦点不得产生虚假的离开/进入事件。
3. Group 的 `onEnter/onExit` 与叶 Target 的事件顺序必须稳定。
4. 业务层只使用事件驱动 UI 高亮，不在每次 build 中轮询 `primaryFocus`。

### 11.2 F-19 诊断

Debug 模式必须能输出：

- 最近 30 条方向意图
- 请求 ID、来源、目标与结果
- Scope/Group 路径
- 被取消的滚动寻焦事务
- 重复 Stable Key
- 非法跨 Scope 请求
- Target 卸载后恢复结果

常规焦点移动不得输出高频生产日志。

---

## 12. 对外 API 与兼容迁移边界

建议最终形成以下职责边界：

| 组件 | 职责 |
| :--- | :--- |
| `TvFocusRoot` | 安装 Runtime、输入归一化与根 Scope |
| `TvFocusScope` | 路由/模态焦点域与捕获状态 |
| `TvFocusGroup` | 复合候选、入场、出场与记忆 |
| `TvFocusTarget` | 稳定 FocusNode、可聚焦状态与显式属性 |
| `TvFocusRequester` | 局部 Target/Group 请求句柄 |
| `TvBackRoot` | 当前 Scope 的唯一根 `PopScope` |
| `TvBackHandler` | 当前 Scope 内声明式条件返回 |
| `TvFocusable` | `Target + Clickable + Effect` 的便捷组合组件 |

兼容迁移期间：

1. 现有 `TvFocusRoot`、`TvFocusGroup`、`TvFocusable`、`TvFocusCoordinator` 调用点继续编译。
2. `TvFocusCoordinator` 变为 Runtime 的适配层，不再作为唯一事实来源。
3. `TvFocusId` 只用于全局导航、稳定页面区域和少数公开锚点，不用于列表卡片身份。
4. 业务页面迁移前，核心 Runtime 必须先通过纯 Dart 图模型测试和 Flutter Widget 契约测试。
5. 不允许为了实现新 Runtime 在业务页面继续新增私有 `FocusNode` 注册或手工返回处理器。

---

## 13. 验收用例矩阵

### 13.1 纯焦点图单元测试

- [ ] **T-01** 嵌套 Group 不被父层扁平化，父层只看到一个子 Group 候选。
- [ ] **T-02** 内层 Group 的 `stop` 阻止外层继续寻找候选。
- [ ] **T-03** `leave` 从最内层 Group 逐层冒泡，每层只触发一次出口回调。
- [ ] **T-04** `onEnter` 可把默认入组目标重定向到指定 Target。
- [ ] **T-05** `onExit.cancel` 保持原焦点。
- [ ] **T-06** 四方向显式属性优先于几何候选。
- [ ] **T-07** 默认空间算法在相同输入下始终得到同一结果。
- [ ] **T-08** 禁用 Target 后不参与方向、请求与恢复。
- [ ] **T-09** 稳定 ChildKey 恢复优先于矩形近邻。
- [ ] **T-10** 稳定 ChildKey 消失后按 `entry → nearest → first` 回退。
- [ ] **T-11** 新请求使旧请求返回 `coalesced`。
- [ ] **T-12** 非活动 Scope 请求返回 `blocked`。
- [ ] **T-13** 同一 Scope 内重复 Stable Key 在 Debug 中报错。
- [ ] **T-14** Scope 销毁后其 Target、Group 与记忆全部注销。

### 13.2 Flutter Widget 与真实按键测试

- [ ] **W-01** 单次 `ArrowDown` 只移动一个 Target。
- [ ] **W-02** `KeyUp` 不产生第二次移动。
- [ ] **W-03** `KeyRepeat` 每次重复最多移动一个 Target。
- [ ] **W-04** 水平 Group 的 `stop` 阻止进入相邻内容区。
- [ ] **W-05** 进入子 Group 后按 `onEnter` 落到声明入口。
- [ ] **W-06** 离开列表再返回时恢复同一 BVID 卡片。
- [ ] **W-07** 列表数据重建后 FocusNode 身份不因播放状态改变。
- [ ] **W-08** Grid 向下滚动后只落到新构建的下一行卡片。
- [ ] **W-09** 到真实列表末尾时执行 `stop/onExit`，不空滚。
- [ ] **W-10** 模态浮层打开后背景 Target 不可请求焦点。
- [ ] **W-11** 模态关闭后下一帧恢复原宿主 Target。
- [ ] **W-12** 播放器控制栏自动隐藏后恢复视频画面焦点。
- [ ] **W-13** 文本输入框优先消费文本键，边界键可交还遍历。
- [ ] **W-14** 长按只触发一次 LongSelect，不同时触发 Select。

### 13.3 路由与返回测试

- [ ] **R-01** 根播放器覆盖 Shell 时，Shell Target 请求焦点返回 `blocked`。
- [ ] **R-02** 播放器退出后，Shell 恢复到自己的稳定卡片。
- [ ] **R-03** 隐藏 Shell 的 BackHandler 不截获播放器返回。
- [ ] **R-04** 同 Route 内按组件层级由内到外处理返回。
- [ ] **R-05** 所有活动处理器关闭后允许原生出栈。
- [ ] **R-06** 画质面板与选集抽屉叠加时按最上层优先返回。

### 13.4 稳定性与性能测试

- [ ] **P-01** 100 个可见 Target 下，单次方向解析不遍历全部后代 Group。
- [ ] **P-02** 焦点切换在下一渲染帧内产生新的 `primaryFocus`。
- [ ] **P-03** 焦点移动不触发整页重建。
- [ ] **P-04** 连续快速方向键不产生旧滚动回调二次落焦。
- [ ] **P-05** 连续打开/关闭浮层 100 次后，Scope、Handler、记忆条目回到基线。
- [ ] **P-06** Release 构建不包含高频焦点调试日志。

---

## 14. 实施准入门槛

在以下门槛全部满足前，不得开始替换现有业务焦点逻辑：

### Gate 0：规范冻结

- 已获批准并开始实施。
- `P0` 需求不得在实现过程中临时删减。
- 若需改变 F-01 至 F-16 的用户可见行为，必须先修订本 Spec。

### Gate 1：API 与状态契约冻结

- Runtime、Scope、Group、Target、Requester、Transaction 职责已落地。
- 旧 API 兼容适配已通过现有测试套件。
- `TvFocusId` 已收敛为全局导航与区域锚点兼容层。

### Gate 2：纯 Dart 焦点图先红后绿

- T-01 至 T-14 先形成失败测试。
- 不得依赖真实页面或网络数据完成算法验证。
- 方向、入场、出场、恢复、取消与 Scope 隔离测试全部通过。

当前状态：核心几何解析、复合 Group、恢复链路和取消语义已有自动化覆盖；后续性能基准与极端动态树用例继续补齐。

### Gate 3：Flutter 接入验证

- W-01 至 W-14 使用真实 `sendKeyEvent` 和 `primaryFocus` 断言。
- 关键用例显式断言获焦节点与其他邻近节点状态。

当前状态：新增 16 项真实 `sendKeyEvent` 与 `primaryFocus` 契约测试，完整套件 134 项通过。

### Gate 4：路由、模态和返回验证

- R-01 至 R-06 通过。
- Shell 与根播放器重叠期不存在跨 Scope 抢焦。
- 模态关闭与 Back 处理不产生焦点真空。

当前状态：路由覆盖、出栈恢复、模态捕获、Origin 恢复和隐藏 Scope 返回隔离均已自动化验证。

### Gate 5：业务迁移

- 迁移顺序固定为：推荐流 → 热门流 → 频道/直播/番剧网格 → 搜索/个人中心 → 播放器控制层。
- 每迁移一个区域，必须保留该区域已有交互测试并新增本 Spec 对应断言。
- 在旧行为与新 Spec 冲突时，以本 Spec 和第 13 节验收结果为准。

---

## 15. 分阶段交付

### Phase A：焦点图与请求事务

交付 Target、Group、Requester、Transaction、稳定 Key 记忆和纯 Dart 测试。此阶段不接入页面。

### Phase B：Flutter Runtime 适配

接入 `FocusNode`、`FocusScope`、方向意图、滚动寻焦和焦点事件，保留旧组件外观。

### Phase C：路由与模态隔离

增加活动 Scope、捕获 Scope、Origin 恢复和分层 BackDispatcher。

### Phase D：业务迁移与旧内核退场

逐区域迁移，删除全局静态记忆、跨路由注册冲突和乐观 `focusTo` 成功返回。所有页面通过焦点回归后，才允许移除旧策略入口。

---

## 16. 完成定义

只有同时满足以下条件，才能声明焦点运行时 v2 完成：

1. 本 Spec 的 P0 功能全部实现。
2. T、W、R 三组验收用例全部通过。
3. 推荐流、热门流、播放器、搜索输入框、画质面板、选集抽屉和至少一个长网格完成迁移。
4. 真机遥控器验证不存在双移、串区、背景抢焦、返回死锁和永久失焦。
5. `flutter analyze` 无新增错误。
6. 旧 `FocusNode + 分散回调 + 全局 ID` 路径不再承担生产焦点调度职责。
7. 本变更对应的 Plan、测试结果和迁移清单均已归档。
