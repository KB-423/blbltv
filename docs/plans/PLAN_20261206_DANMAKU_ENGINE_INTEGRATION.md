---
name: Danmaku Engine & Full-Player Integration
description: Integrate real Bilibili Protobuf/XML danmaku fetching, persistent settings, and a 60fps collision-free Canvas overlay across Home/Popular, Video, and Bangumi/Cinema players.
---

# 实施记录：Bilibili 真实弹幕引擎与全播放器接入

## 1. 修改内容

### 1.1 弹幕数据模型、协议解析与分片仓库
- **`lib/core/constants/api_constants.dart`**：新增 `/x/v2/dm/web/seg.so`（Protobuf 分片主接口）与 `/x/v1/dm/list.so`（XML 兜底接口）。
- **`lib/core/danmaku/danmaku_model.dart`**：
  - 定义 `DanmakuMode`（滚动 / 顶部 / 底部）与 `DanmakuItem`；
  - 实现零第三方依赖的 Protobuf 线协议解码器 `parseDanmakuSegProtobuf`（解析 `DmSegMobileReply` / `DanmakuElem`，过滤 `mode >= 7` 高级代码弹幕并按 `progressMs` 排序）；
  - 实现 XML 兜底解码器 `parseDanmakuXml`（自动反转义 HTML 实体）。
- **`lib/core/danmaku/danmaku_repository.dart`**：
  - 按 6 分钟分片拉取 `seg.so`，分片 1 异常或为空时自动降级 `list.so` XML（兼容 raw deflate / zlib / 明文）；
  - 内置 8 个 `cid` 的 LRU 分片缓存，重复 Seek 或循环播放不重复请求。

### 1.2 全局持久化弹幕配置与 60fps Canvas 弹幕引擎
- **`lib/core/danmaku/danmaku_settings_provider.dart`**：通过 `SharedPreferences` 持久化 `enabled`、`fontSizeScale`、`speedScale`、`displayArea`、`opacity`。
- **`lib/core/danmaku/tv_danmaku_overlay.dart`**：
  - 基于 `Ticker` + 单一 `CustomPaint` + `RepaintBoundary` 渲染，零每帧 Widget 树重建；
  - 弹幕入场一次性预构建描边+填充双层 `TextPainter` 并缓存复用，离屏/Seek/关闭/卸载时立即 `dispose`；
  - 滚动轨道采用入场间距 + 追及速度双重防重叠算法，顶部/底部固定弹幕独立轨道；密度上限 56 条；
  - 自动跟随播放进度、暂停冻结、倍速同步、Seek 二分重置，以及距下分片 20 秒内自动预取；
  - 外层 `IgnorePointer` + `ExcludeSemantics`，绝不干扰遥控器焦点。

### 1.3 全播放器接入
- **推荐 & 热门背景播放器**（`lib/features/main/presentation/widgets/global_tv_video_surface.dart`、`lib/features/home/presentation/providers/recommend_player_provider.dart`）：视频首帧就绪且非直播流时自动叠加实时弹幕，控制浮层中的弹幕开关、字号、速度、区域设置同步持久化生效。
- **全屏视频播放器**（`lib/features/player/presentation/screens/tv_player_screen.dart`）与 **影视/番剧播放器**（`lib/features/bangumi/presentation/screens/tv_bangumi_player_screen.dart`）：叠加 `TvDanmakuOverlay` 并在 `lib/features/player/presentation/widgets/tv_player_controls.dart` 新增「弹幕: 开/关」快捷切换按钮。

## 2. 验证结果

- 新增测试：[danmaku_engine_test.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/test/danmaku_engine_test.dart) 4/4 通过，全量 `flutter test` **205 / 205** 全部通过。
- `flutter build apk --release` 成功产出签名 Release APK，已在小米电视真机（`192.168.5.7:5555`）实测确认真实弹幕正常飘屏、描边清晰、不抢焦点、无报错崩溃。
