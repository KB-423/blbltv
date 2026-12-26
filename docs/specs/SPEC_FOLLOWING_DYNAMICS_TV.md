# SPEC_FOLLOWING_DYNAMICS_TV

> **文档标识**：`SPEC-FOLLOWING-DYNAMICS-TV`
> **生效模块**：`TvTopHeader`, `NavRailFocusService`, `TvDynamicsScreen`,
> `TvDynamicDetailScreen`, `TvDynamicImageLightbox`, `DynamicsFeedNotifier`,
> `DynamicDetailNotifier`, `DynamicsRepository`
> **遵循规范**：`AGENTS.md` 第 2、5、6 节

---

## 1. 业务目标与触发按键

### 1.1 业务目标

在 TV 主框架顶栏提供一级入口“动态”，采用「左侧关注 UP 主筛选栏 + 右侧富媒体动态流」布局。
视频与直播类（含转发视频/番剧/直播）直达统一全屏播放器（不展示评论）；
文字、图文、专栏与转发非视频动态支持进入独立全屏详情页（左侧完整文图与多图画廊 + 右侧常驻只读评论区）。

### 1.2 触发方式

| 操作 | 触发条件 | 结果 |
| :--- | :--- | :--- |
| 顶栏 OK | 焦点位于“动态”入口 | 进入 `/dynamics`；若当前已在动态页，则保持顶栏焦点 |
| 顶栏 Down | 焦点位于“动态”入口 | 首焦进入右侧动态列表；优先恢复最后浏览的动态项 |
| 动态卡 Left | 焦点位于动态流卡片 | 进入左侧“关注 UP 主”筛选栏 |
| UP 栏项 OK | 焦点位于左侧“全部关注”或某位 UP 主 | 切换 `host_mid` 过滤右侧动态流，左侧焦点不丢失 |
| UP 栏项 Right | 焦点位于左侧 UP 筛选栏 | 返回右侧动态流 |
| 动态卡 OK | 视频 / 番剧 / 直播（含转发） | 直达统一全屏播放器（无评论） |
| 动态卡 OK | 文字 / 图文 / 专栏 / 转发非视频 | 进入 `/dynamics/detail/:id` 全屏详情页 |
| 详情页图片 OK | 焦点位于多图画廊任一图片 | 打开 `TvDynamicImageLightbox` 全屏看图，左右切换，返回恢复原图焦点 |
| 详情页 Left / Right | 焦点在左侧内容区 / 右侧评论区 | 在文图区与只读评论区之间无缝切换焦点 |
| 评论排序 OK | 最热 / 最新按钮 | 切换评论排序并重新拉取首屏评论 |
| 返回键 | 详情页 / 看图灯箱 | 逐级退回上一层 |

---

## 2. 严格作用域边界

1. 列表数据仅来自 `/x/polymer/web-dynamic/v1/feed/all`（支持 `host_mid`），关注 UP 列表仅来自 `/x/polymer/web-dynamic/v1/portal`，详情来自 `/x/polymer/web-dynamic/v1/detail`，评论来自 `/x/v2/reply/wbi/main`（失败降级 `/x/v2/reply/main`）。
2. 未登录时不发起关注动态请求，展示登录引导。
3. 详情页右侧评论区**严格只读**，严禁提供任何回复输入框、发评论按钮或评论点赞伪造操作。
4. 视频类动态（含转发视频）不进入详情页或评论区，直达对应播放器。
5. 分页与排序切换均受请求代数保护，旧请求晚返回不得覆盖新状态。

---

## 3. 验收标准

- [ ] 左侧 UP 主筛选栏可见并展示更新红点，左右键可在栏与流之间无缝切焦。
- [ ] 视频 / 转发视频 OK 直达 `/player/:bvid`；番剧直达 `/bangumi/player/:seasonId`；直播直达 `/live/player/:roomId`。
- [ ] 文字 / 图文 / 转发图文 OK 进入 `/dynamics/detail/:id`，左侧完整正文+多图，右侧只读评论含内联 2~3 条热门子回复及「最热/最新」排序切换。
- [ ] 详情页图片 OK 进入全屏看图模态路由，左右切换并显示 `index / total`，返回关闭并归还焦点。
- [ ] 1280×720 与 1920×1080 下无布局溢出，焦点高亮清晰。
