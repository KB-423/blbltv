---
name: channel-feed-consistency
description: 修复频道页因旧版 dynamic/region 接口下线(-404)导致全部退化为少量排行榜数据(1~11条)及翻页失败的问题，切换至官方 cate/search 与 newlist 真分页接口，保证各频道稳定返回 20 条/页。
---

# PLAN_20261128_CHANNEL_FEED_CONSISTENCY

## 为什么修改
1. **旧接口已下线 (`code: -404`)**：实测 B 站官方 `/x/web-interface/dynamic/region` 对所有频道 `rid` 均返回 `-404`，导致 `pn=1` 全部回退到 `/x/web-interface/ranking/region?day=3`。
2. **数据量严重不均且翻页失效**：`ranking/region` 仅返回近 3 日热榜，小分区仅有 1~5 条数据（如 `rid=230` 仅 1 条、`rid=24` 仅 2 条、`rid=232` 仅 5 条），大分区仅有 10~11 条；且 `pn >= 2` 时因跳过兜底直接抛错导致无法加载更多。

## 修改了什么
1. **新增官方分页端点** ([`api_constants.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/constants/api_constants.dart))：
   - 新增 `channelCateSearch = 'https://s.search.bilibili.com/cate/search'` 与 `channelNewList = '/x/web-interface/newlist'`。
2. **重构频道数据拉取路由** ([`channel_repository.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/channel/data/repositories/channel_repository.dart))：
   - 细分频道优先请求 `cate/search`（`order=click`, `pagesize=20`），所有 70+ 细分频道均稳定返回 20 条/页并支持翻页；
   - 一级主频道（如游戏 4、动画 1、科技 188 等）走 `/x/web-interface/newlist`（`ps=20`），稳定返回 20 条/页并支持翻页；
   - 针对无独立 `newlist` 入口的一级合集频道（汽车 223、动物圈 217、运动 234），并发聚合其下子频道同页数据并去重截取满 `ps`（20）条；
   - 兼容 `//` 协议相对封面链接补全 `https:` 及字符串数字字段（`play: "1076280"`）安全解析。
3. **补充自动化测试** ([`test/channel_and_popular_test.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/test/channel_and_popular_test.dart))：
   - 覆盖 `cate/search`、`newlist` 与合集频道聚合路径的解析与条数一致性。
