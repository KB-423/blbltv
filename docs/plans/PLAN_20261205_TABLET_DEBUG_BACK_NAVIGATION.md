---
name: PLAN_20261205_TABLET_DEBUG_BACK_NAVIGATION
description: 修复平板调试虚拟遥控器返回按钮绕过 TvBackRoot 导致无响应的问题，并统一系统返回链路。
---

# 平板调试返回键

## 修改内容

1. 虚拟遥控器未消费 `Escape` 时改为直接调用根 Navigator 的 `maybePop()`，不再先用
   `canPop()` 拦截，使 `PopScope`、`TvBackRoot` 与页面返回处理能够执行。
2. “返回”发送按键前不再强制寻找焦点，避免 `primaryFocus == null` 时
   `nextFocus()` 空值异常阻断返回。
3. 补齐应用入口失焦自愈中的 `dynamics` 路由到顶栏“动态”的映射。
4. 新增平板调试返回 Widget 测试，验证 Shell 根页面不可原生 Pop 且无焦点时仍能触发业务返回。

## 为什么修改

平板没有实体遥控器，返回依赖应用内虚拟遥控器。原实现仅调用
`rootNavigatorKey.currentState.maybePop()`，但 `ShellRoute` 在根导航器中通常没有可 Pop
页面，因此返回请求被静默丢弃，也不会进入 `TvMainShell` 的返回处理。

## 验证

- 平板虚拟遥控器返回测试通过，覆盖 Shell 根页面不可原生 Pop 且当前无焦点的场景。
- 动态页、主框架、普通播放器、直播播放器与番剧播放器定向回归共 13 项通过。
- 完整 Flutter 测试套件 183 项通过。
- `dart analyze` 无错误；仅保留仓库既有的 Material 导入迁移提示。
