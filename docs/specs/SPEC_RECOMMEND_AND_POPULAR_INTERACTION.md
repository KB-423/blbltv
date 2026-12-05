# SPEC-001: 推荐与热门视频流大屏交互契约与作用域边界规范

> **文档标识**：`SPEC-001-RECOMMEND-POPULAR-INTERACTION`  
> **生效模块**：`TvRecommendRail`, `TvPopularRail`, `RecommendPlayerNotifier`, `PopularPlayerNotifier`, `TvTopHeader`, `TvCategoryBar`  
> **遵循规范**：`AGENTS.md` 第 6 节（需求工程、交互契约与作用域边界规范）

---

## 1. 业务需求总览与设计目标

| 需求特性 | 触发机制 | 核心目的 | 严格限制与约束 |
| :--- | :--- | :--- | :--- |
| **5秒静止纯享** | 焦点处于导轨卡片内且 5 秒无任何按键 | 隐藏列表与顶栏，大屏无遮挡纯净沉浸观影 | **仅限焦点在视频流导轨内部有效**；移至顶栏必须立即销毁倒计时。 |
| **3秒悬停切台** | 焦点落在非当前播放的卡片停留满 3 秒 | 自动将背景播放器换流为该视频，无需用户按确定 | **仅限焦点在视频流导轨内部有效**；移开卡片或移出导轨必须立即取消。 |
| **OK 键选片起播** | 在任意卡片按下遥控器确定键 (OK) | 立即在背景起播选中的视频 | **焦点必须绝对死锁在当前卡片，禁止跳焦；导轨与顶栏不隐匿**。 |
| **顶栏 Compact 联动** | 导轨向下移动至第 2 项 (index > 0) | 腾出纵向空间，分类栏平滑收起至高度 0 | 仅收起第二行分类栏，第一行（搜索/账号/时间）常驻精简；移回首项展开。 |
| **居中槽位锁定换焦** | 导轨中部上下移动或从顶栏重新进入导轨 | 获焦环保持在视窗同一物理槽位，视频卡片队列移动 | 行为由 `TvLazyColumn(focusAlignment: center)` 统一负责；推荐/热门页只声明策略，不自行计算 offset。 |

---

## 2. 交互契约与作用域边界矩阵 (Scope & Boundary Matrix)

```mermaid
stateDiagram-v2
    [*] --> InRailBrowsing: 焦点进入视频流卡片

    state InRailBrowsing {
        [*] --> CardFocused: 停留在卡片 index
        CardFocused --> HoverCountdown: 启动 3s 切台倒计时
        CardFocused --> IdleCountdown: 启动 5s 纯享倒计时
        HoverCountdown --> AutoSwitched: 3s 达成，换流切播 (列表与焦点保持)
        IdleCountdown --> PurePlayback: 5s 达成，淡出列表与顶栏 (进入全屏纯享)
    }

    InRailBrowsing --> OutOfRail: 遥控器按向上键或向左键移出视频流 (如进入顶栏/分类/搜索)
    
    state OutOfRail {
        [*] --> CancelAllTimers: 第 0 毫秒立即灭活 3s 与 5s 倒计时
        CancelAllTimers --> StableBrowsing: 顶栏稳定操作，绝不触发自动隐藏
    }

    OutOfRail --> InRailBrowsing: 遥控器向下按键或返回键恢复视频流焦点
```

### 契约详情与防御条款

### 条款 1：自动化 Timer 作用域硬守卫 (Timer Scope Guardian)
1. **启动前提**：
   - `_idleTimer`（5 秒）与 `_hoverPlayTimer`（3 秒）**仅允许在焦点明确位于视频导轨内部时启动**。
2. **失焦第 0 毫秒即时灭活**：
   - 当用户按“上方向键”离开导轨第 0 项、或按“向左键”离开导轨，焦点移入顶部导航栏（`TvTopHeader`、`TvCategoryBar`）或侧边栏时：
   - 必须通过 `DpadRegion` 的失焦回调或 `Focus` 监听，**在第 0 毫秒立即同步调用 `notifier.cancelAllTimers()`**；
   - 严禁在顶栏操作时后台继续倒数！严禁在顶栏时触发 `enterPurePlayback()`！

### 条款 2：OK 键选片起播与焦点绝对不变性 (Focus Immutability on Select)
1. **按键行为**：
   - 用户在第 `k` 项卡片按下遥控器 `Select` / `OK` / `Enter` 键；
2. **视觉响应**：
   - 背景全屏单例播放器换流并起播第 `k` 项视频；
   - 第 `k` 项卡片更新为“播放中”高亮边框与徽标；
   - **导轨不消失！顶栏不消失！绝不进入 `enterPurePlayback()`**；
3. **焦点契约（硬性红线）**：
   - **卡片项禁止动态置换 FocusNode**（严禁 `focusNode: isCurrentlyPlaying ? activeNode : null`）；
   - 每个卡片项持有稳定的持久 FocusNode；
   - 起播后，**主焦点（`primaryFocus`）必须 100% 保持在第 `k` 项卡片上，严禁漂移到第 `k-1` 或第 `k+1` 项**！

### 条款 3：顶栏精简联动与分类栏收展 (Compact Top Bar Linkage)
1. **向下移动至第 2 项及以后 (`index > 0`)**：
   - 触发 `topBarDisplayModeProvider.notifier.showCompact()`；
   - 第二行分类栏通过 `AnimatedSize` 在 280ms 内连续坍缩至高度 0；
   - 第一行顶栏精简为紧凑图标；
   - 下方内容区伴随 `Curves.easeOutCubic` 丝滑上移，**无任何焦点晃动与跳帧**；
2. **向上返回至第 1 项 (`index == 0`)**：
   - 触发 `topBarDisplayModeProvider.notifier.showFull()`；
   - 分类栏平滑展开至原始高度；
   - 在第 0 项继续按上键时，平滑交接回顶部分类栏当前选中的 Tab。

### 条款 4：纯享播放与控制栏退出时的焦点精准自愈
1. **纯享模式退出（按返回键或方向键）**：
   - 列表淡入恢复显示；
   - 焦点必须精准自愈交接给 `currentIndex` 对应的卡片节点，绝不随机落焦。

### 条款 5：居中槽位锁定与再次进入导轨
1. **基础组件职责**：
   - `TvLazyColumn` 提供 `TvLazyFocusAlignment.center`；
   - LazyColumn 监听当前获焦 Target 的 `focusOrder`，并以 `estimatedItemExtent` 和
     `contentPadding.top` 解析居中槽位；
   - 获焦项与 offset 必须在下一帧绘制前同步更新；禁止使用 `animateTo` 让列表追赶焦点。
2. **业务层职责**：
   - 推荐/热门页只负责决定哪个 `FocusNode` 应该获焦，以及播放、悬停和分页业务语义；
   - 已挂载卡片的常规上下换焦不得再在业务页重复计算滚动 offset；
   - 目标卡片尚未挂载时，业务页可先请求 LazyColumn 预滚动以挂载目标，随后仍由 LazyColumn
     完成最终居中锁定。
2. **再次进入导轨**：
   - 从顶栏、纯享播放或控制层回到导轨时，必须先恢复目标卡片对应的滚动锚点；
   - 目标卡片挂载后，其第一帧获焦位置必须与离开导轨前的视觉槽位一致。
3. **边界例外**：
   - 当目标居中 offset 被 `0` 或 `maxScrollExtent` 截断时，允许焦点位于列表可见区域靠近边缘的位置；
   - 该边缘偏移必须是滚动边界导致的确定结果，不允许来自动画追赶。

---

## 3. 验收标准与测试用例 (Acceptance Criteria)

- [ ] **用例 1 (作用域边界防护)**：
  从导轨第 0 项按上键将焦点移动到顶栏分类 Tab，在顶栏停留静止超过 10 秒，**顶栏和导轨必须稳如泰山保持可见，绝不允许触发隐藏**。
- [ ] **用例 2 (选片焦点防跳动)**：
  遥控器移动到卡片第 2 项，按确定键 (OK) 起播。**背景立即切流起播，导轨保持可见，焦点稳定留在第 2 项，绝不跳到第 1 项或第 3 项**。
- [ ] **用例 3 (导轨内 5 秒纯享正常工作)**：
  焦点处于导轨内部任意卡片，5 秒不操作，正常淡出导轨与顶栏进入全屏纯享。
- [ ] **用例 4 (顶栏联动平滑)**：
  向下移动到第 2 项分类栏收缩，移回第 1 项分类栏展开，平滑丝滑无高度跳变。
- [ ] **用例 5 (首帧槽位锁定)**：
  导轨中部按向下键后，只执行一次 `pump()` 的首帧中，新获焦卡片的中心 `dy` 必须与旧卡片一致；不能等待 250ms 动画结束后才对齐。
- [ ] **用例 6 (再次进入导轨)**：
  焦点离开导轨到顶栏后，即使滚动 offset 被人为偏移，再按向下键返回导轨时，首帧仍必须回到原卡片的固定视觉槽位。
- [ ] **用例 7 (基础组件独立性)**：
  不依赖推荐/热门业务，仅使用 `TvLazyColumn(focusAlignment: center)` 与带 `focusOrder` 的
  `TvFocusable`，换焦首帧的视觉中心必须保持不变。
