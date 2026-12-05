---
name: search-tv-ime-and-focus-exit
description: Records the implementation plan for fixing TV search system IME invocation and trapped input focus.
---

# 搜索页电视输入法与焦点退出修复

## 修改内容

1. 新增 TV IME 能力接口、稳定结果类型、Riverpod 注入点和 `lib/native/` 下的唯一 MethodChannel 实现。
2. 搜索页拆分为“输入框焦点外壳”和“文本编辑焦点”两层；页面首次进入只落焦外壳，OK 才进入编辑态。
3. 编辑态通过 Flutter `Shortcuts` 覆盖上下方向键，向上回顶栏、向下回热搜或搜索结果，并在退出时隐藏 IME。
4. 使用 `TvBackHandler` 处理编辑态返回，保持全应用单一 `TvBackRoot` 的返回架构。
5. Android 原生 `showIme` 增加焦点视图解析、短重试与 `toggleSoftInput` 兜底，并通过 IME Insets 确认键盘真正可见后才返回成功。
6. 增加遥控器 `KeyDownEvent` 焦点断言和 IME Fake 调用测试。
7. 输入法边界返回不可用时，搜索页显示明确但不打断输入的重试提示。

## 修改原因

1. 现有搜索页在 Widget 内直接创建 MethodChannel，违反原生边界规范，也导致输入法失败缺少可诊断结果。
2. Android TV 常被系统识别为连接了物理键盘，Flutter 默认文本输入连接不会自动展示软键盘；原实现又无条件返回成功，无法判断 `SHOW_FORCED` 是否真正生效。
3. 文本编辑节点获得焦点后会消费方向键；页面父级 `TvFocusable.onDirection` 无法收到这些按键，因此必须使用文本编辑快捷键层显式接管退出动作。
4. 页面进入时直接请求文本编辑焦点会越过“OK 唤起输入法”的交互契约，也让焦点状态和 IME 状态难以同步。

## 验证记录

1. `search_screen_test.dart` 全部通过，覆盖 IME Fake 调用、上下键焦点交接、顶栏返回和编辑态返回。
2. `rapid_navigation_focus_test.dart` 与 `spec_004_tv_optimization_and_interaction_test.dart` 通过。
3. 小米电视 `MiTV MFFU0` 真机 Debug 验证：输入框向下键立即落焦热搜首项，返回键回到输入框外壳，文本编辑态向上键落焦顶栏搜索入口。
4. 同一电视的系统日志确认应用请求已带 `mRequestedShowExplicitly=true / mShowForced=true`；默认搜狗电视输入法服务被系统标记为 `process is bad`，导致 `InputMethodManagerService` 无法连接。该失败发生在系统输入法进程启动阶段，需要电视重启或系统输入法恢复后才能显示键盘。
5. Release 真机确认：失败时显示“电视输入法暂未响应”提示；从输入框按下键仍能直接进入热搜首项。
6. Release APK 已使用正式签名构建并成功安装、启动。
