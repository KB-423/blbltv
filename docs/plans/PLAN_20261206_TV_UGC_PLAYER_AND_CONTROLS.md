---
name: TV UGC Player & Unified Control Architecture
description: Implement standalone type-based TvUgcPlayer with OK-key 3-state machine, minimal top info, circular-to-pill action row, bottom card-group ListView, and transparent right-side 2-level option stack across Home, Popular, and Full-screen Video Player.
---

# 实施记录：按视频类型封装的 `TvUgcPlayer` 整页播放器与控制浮层

## 1. 修改内容

### 1.1 规范与数据契约
- **`docs/specs/SPEC_TV_UGC_PLAYER_AND_CONTROLS.md`**：冻结 UGC 整页播放器架构、OK 键三态联动、底部卡片组 ListView 与右侧透明选项栈契约。
- **`lib/features/player/presentation/ugc/tv_ugc_player_contract.dart`**：定义 `TvUgcPlayerData`、`TvUgcPlayerActions`、`TvUgcCardGroup`、`TvUgcCdnLine`、`TvUgcPlayMode`，将播放器控制 UI 与具体页面彻底解耦。

### 1.2 核心组件实现
- **`lib/features/player/presentation/ugc/tv_ugc_right_option_stack.dart`**：
  - 实现 `Stack` 右边缘对齐、**完全透明背景**、**4px 圆角**灰黑/白按钮的垂直选项栈（画质 / 倍速 / 合集 / 视频详情 / 设置）；
  - 支持「设置」一级（`播放方式`、`弹幕设置`、`线路选择`）→ 二级子页入栈覆盖，按 `Back` 逐级出栈；
  - 实现 `TvUgcShareQrDialog` 手机扫码分享二维码弹窗。
- **`lib/features/player/presentation/ugc/tv_ugc_control_overlay.dart`**：
  - 左上角纯净无装饰 `Text`（稿件标题 + 当前多少人在看）；
  - 底部限高 252px 分段纵向 `ListView`（无外层背景容器）：
    - Block 0：圆形→获焦展开胶囊互动行（追更/点赞/点踩/投币/收藏/转发/视频详情）+ 不可获焦播放态图标与默认首焦进度条 + 功能行（合集/弹幕/画质/倍速/设置 + 进度/总时长），底缘露出 Block 1 推荐卡片上边缘；
    - Block 1+：单行卡片组（`相关推荐`、`UP主更多作品` 等），下滚时 Block 0 整体滚走消失，点击卡片原地切流起播。
- **`lib/features/player/presentation/ugc/tv_ugc_player.dart`**：
  - 独立整页 UGC 播放器组件，内置 OK 键三态联动（播放无浮层→暂停+显浮层；进度条OK→隐浮层+播放；暂停无浮层→不显浮层直接播放）、右侧栈打开自动隐藏底部控制栏、独立路由画面与弹幕承载。

### 1.3 三大 UGC 场景统一接入
- **首页推荐**（`lib/features/home/presentation/screens/tv_home_screen.dart`）
- **热门页**（`lib/features/popular/presentation/screens/tv_popular_screen.dart`）
- **全屏独立视频播放页**（`lib/features/player/presentation/screens/tv_player_screen.dart`）

## 2. 验证结果

- 新增测试：`test/tv_ugc_player_test.dart` 覆盖 OK 键三态联动、圆形→胶囊展开、底部卡片组滚出与返回、右侧透明选项栈二级入栈出栈；更新 `test/spec_001_interaction_test.dart`。
- 全量 `flutter test` **207 / 207** 全部通过。
- `flutter build apk --release` 成功产出签名 Release APK，并在小米电视真机（`192.168.5.7:5555`）实测通过。
