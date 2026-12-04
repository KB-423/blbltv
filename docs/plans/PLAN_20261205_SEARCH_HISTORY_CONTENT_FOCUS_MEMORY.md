---
name: PLAN_20261205_SEARCH_HISTORY_CONTENT_FOCUS_MEMORY
description: 修复搜索热搜向上跳过输入框，以及搜索/历史页面顶栏向下或确认无法恢复内容焦点的问题。
---

# 搜索与历史内容焦点记忆

## 复现路径

1. 搜索页输入框 → 下到“大家在搜” → 上键直接进入顶栏；随后向下或 OK 无法进入内容区。
2. 历史/用户页未登录时 QR 刷新按钮获焦 → 上到顶栏；向下无法恢复刷新二维码焦点。

## 修改内容

1. 新增基础组件 `TvFocusMemoryBoundary` 与 `TvFocusMemoryController`，记录内容区域最后一个真实
   `FocusNode`，并提供同步恢复入口。
2. 搜索页注册内容焦点恢复回调：优先恢复最后控件，没有记忆时回搜索输入框。
3. 热搜词按上键改为直接聚焦搜索输入框，不再跳到 `topSearch`。
4. 用户/历史页注册内容焦点恢复回调；未登录回退“刷新二维码”，登录后回退资产入口。
5. 搜索与历史顶栏入口在本路由下按 OK 时执行内容焦点恢复；跨路由进入时才执行 `context.go`。
6. 页面 dispose 使用缓存的焦点服务和注册令牌注销回调，避免通过已卸载的 `ref` 访问 Provider。

## 验证

- 搜索热搜上键落回 `SearchTextField`。
- 顶栏 `topSearch` 向下与 OK 均恢复 `SearchTextField`。
- 用户中心顶栏 `topHistory` 向下与 OK 均恢复 `UserLoginRefresh`。
- 旧页面注销不会清空新页面的内容焦点恢复回调。
