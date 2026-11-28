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
