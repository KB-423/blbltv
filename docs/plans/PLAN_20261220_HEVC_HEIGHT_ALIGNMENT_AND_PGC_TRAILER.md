---
name: HEVC_HEIGHT_ALIGNMENT_AND_PGC_TRAILER
description: 修复 BV1dsHL6oEQN（1920x1076）非 8 像素垂直对齐导致底部绿屏乱码，以及仅有预告片/PV 的 PGC 剧场版（如辉夜大小姐想让我告白 剧场版 season_id=44864）无法加载与状态提示不符的问题
---

# PLAN_20261220_HEVC_HEIGHT_ALIGNMENT_AND_PGC_TRAILER

## 1. 修改了什么

1. **升级 HEVC 垂直步长对齐风控至 8 像素**（[player_repository.dart](../../lib/features/player/data/repositories/player_repository.dart)）：
   - 实测 `BV1dsHL6oEQN` 原始尺寸为 `1920×1076`（水平 `1920 % 128 == 0`，但垂直 `1076 % 4 == 0` 且 `1076 % 8 == 4 != 0`），原 `h % 4 != 0` 未覆盖，导致 MediaTek `c2.mtk.hevc.decoder` 硬件直通层在画面底部出现绿屏/乱码条。
   - 将 `hasHevcStrideRisk` 升级为 `(w > 0 && w % 128 != 0) || (h > 0 && h % 8 != 0)`，对 `1920×1076` 等非 8 像素垂直对齐流自动避开 HEVC 切 AVC/AV1；所有标准分辨率（`360/480/720/1080/1440/2160` 均满足 `h % 8 == 0`）保持 HEVC 优先不受影响。
2. **PGC 仅预告片/未上线正片回退解析与状态对齐**（[bangumi_repository.dart](../../lib/features/bangumi/data/repositories/bangumi_repository.dart)、[bangumi_player_provider.dart](../../lib/features/bangumi/presentation/providers/bangumi_player_provider.dart)）：
   - 实测《辉夜大小姐想让我告白 剧场版》（`season_id=44864`）接口返回 `episodes: []`、`publish.pub_time_show: "敬请期待"`，且 `section` 中含可播放的官方 `PV`（`ep_id=741894, bvid=BV1xL411D7mV, cid=1082713383`）。
   - `BangumiRepository` 新增 `fetchSeasonPlayableContent(seasonId)`：当正片 `episodes` 为空时，自动回退提取 `section` 中带有效 `bvid` 和 `cid` 的预告片/PV（过滤无视频的活动卡片），并标记 `isTrailerOnly` 与 `pubTimeShow`。
   - `BangumiPlayerNotifier._initSeason`：
     - 仅有预告片时直接起播官方预告片，并在标题清晰标注 `（正片敬请期待 · 仅预告）`；
     - 正片与预告均为空时，不再显示生硬的 `番剧加载失败: Exception: 该番剧暂无可播放剧集`，改为准确提示 `该作品正片尚未上线（敬请期待），暂无可播放内容`。
3. **新增单元测试**（[popular_repository_test.dart](../../test/popular_repository_test.dart)、[live_and_bangumi_repository_test.dart](../../test/live_and_bangumi_repository_test.dart)）：
   - 覆盖 `1920×1076`（`BV1dsHL6oEQN`）避开 HEVC 切 AVC；
   - 覆盖 `season_id=44864` 空正片回退 `section` PV 并过滤非视频卡片。

## 2. 为什么修改

修复特定非标准垂直高度视频在联发科电视 HEVC 硬解下的底部绿屏乱码，以及未上线正片/仅含预告片的 PGC 番剧剧场版报错无法播放且状态提示不准确的问题。

## 3. 验证结果与遗留事项

- `flutter analyze`：0 issues。
- `flutter test`：全量通过。
- `flutter build apk --release`：验证通过（若真机在线则同步安装验证）。
- 遗留事项：无。
