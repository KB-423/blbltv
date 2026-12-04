---
name: PLAN_20261205_ANIMATED_CONTENT_SWITCH_RULES
description: 强化仓库动效规则，要求所有内容切换和显示/隐藏必须使用 Animated 组件并提供合适的进入与退出动效。
---

# 强化内容切换与显隐动效规则

## 修改内容

1. 在 `AGENTS.md` 的 Animated 组件强制规范中，明确禁止用裸 `if`、三元表达式、直接
   `Visibility` / `Offstage` 或立即 unmount 完成用户可见内容切换。
2. 规定同位内容切换默认使用 `AnimatedSwitcher + FadeTransition`；浮层使用
   `AnimatedOpacity + AnimatedSlide`；抽屉/面板使用适合场景的简单位移或尺寸动效。
3. 明确退出内容必须保留到动画完成，隐藏或退出中的交互内容必须排除焦点，动画结束后焦点回到宿主。
4. 明确动画时长和曲线必须读取 `resolveTvMotion` 与设计令牌，reduced-motion 下归零但最终状态不变。
5. 同步更新视觉规范与自检清单，新增显隐动画、焦点排除和 reduced-motion 验收项。

## 修改原因

此前规则虽然要求使用 Animated 组件，但没有明确覆盖“条件插入/移除组件”这类最常见的硬切路径。
在 TV 大屏中，内容直接替换、浮层瞬间消失或旧内容立即卸载会产生突兀跳变，也容易在退出过程中
破坏焦点归属。本次把规则细化到可代码审查、可自动化验收的层面。
