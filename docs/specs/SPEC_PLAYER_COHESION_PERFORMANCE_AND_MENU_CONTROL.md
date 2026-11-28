# SPEC-007: 播放器高内聚自愈、全端渲染性能调优与菜单键遥控契约规范

> **规范状态**：已冻结 (APPROVED)  
> **适用版本**：Bili for TV 1.0.0+  
> **关联规范**：SPEC-001 (遥控交互), SPEC-002 (全局播放器调度), SPEC-006 (状态严密闭环)

---

## 1. 业务痛点与技术根因

### 1.1 痛点一：开屏首个视频播放中偶发重头播、音画脱节
* **根因复盘**：
  1. **首播双重并发竞态**：`homeFeedProvider` 首批数据就绪广播时触发 `ref.listen` 的 `playAt(0)`，与页面挂载后的 `initState(resumePlayback)` 产生微秒级并发请求；由于两者均在异步网络拉流前判定 `isPlaying == false`，导致两个独立的播放流水线先后请求 Bilibili 接口；
  2. **动态 CDN URL 击穿幂等校验**：Bilibili API 每次调用均动态返回带有不同鉴权时间戳（`wsTime`）与不同镜像节点（如 `xy...` vs `up...`）的流地址。底层 `GlobalPlayerManager.activateSession` 仅依据 `videoUrl` 字符串全等进行幂等比对，导致第二次请求判定为“换流”，强行调用 `p.open(Media(videoUrl))` 将视频重置回第 0 秒；
  3. **外挂音轨脱节孤立播放**：当 `p.open` 重新挂载视频时，底层通过属性设置的外挂独立 DASH 音频流未被原子化掐断，导致音频继续按原进度推进，而视频被踢回 0 秒，产生音画脱节与重新起播。

### 1.2 痛点二：页面卡顿、图片加载缓慢、动效不丝滑
* **根因复盘**：
  1. **未约束解码尺寸的“显存炸弹”**：`TvNetworkImage` 在 `TvVideoCard` 中仅包裹在 `AspectRatio(16/9)` 下，未显式传入 `width` 与 `height`，导致 `cacheWidth` 与 `cacheHeight` 均为 `null`；Flutter 会将 Bilibili 返回的原始超清大图（1080P~4K）全尺寸解码为未经压缩的 ARGB_8888 像素位图（单张占用 8.3MB 显存），在 TV 弱性能 SOC（1.5G~2G 内存）上频繁触发 GC 顿挫；
  2. **未利用 B 站 CDN 智能转码裁切**：原始图动辄 1.5MB~3MB，未使用 B 站官方 CDN 提供的 `@480w_270h_1c.webp` 压缩规则，导致弱网大屏下载延迟高达数百毫秒。

### 1.3 痛点三：大屏遥控器菜单键（Menu / 82）无法呼出控制栏
* 大屏遥控器拥有独立的 MENU 菜单键（`LogicalKeyboardKey.contextMenu`, Android `KEYCODE_MENU = 82`），用户在视频播放中习惯性按菜单键调出画质、弹幕与选集控制。

---

## 2. 核心架构与交互契约

### 2.1 播放器内核高内聚与幂等守卫 (Cohesive Player Kernel)
1. **全局会话标识幂等守卫**：
   `GlobalPlayerManager.activateSession` 必须以**业务标识符**（`bvid` / `sessionId`）为基准比对。若当前处于激活播放状态且 `session.sessionId == state.activeSession?.sessionId`，坚决判定为同一流，直接返回，绝不重开解码器！
2. **异步流水线单调 Token 取消机制**：
   在 `RecommendPlayerNotifier` 与 `PopularPlayerNotifier` 中维护单调递增的 `_playToken`。在异步网络请求（`fetchDetail` / `fetchPlayUrl`）返回后，若当前 token 已失效，第 0 毫秒立即丢弃，杜绝过期的重复结果干扰当前播放；
3. **音画原子化生命周期绑定**：
   换流时必须原子化执行上一媒体流的彻底终止，同时重置音视频双轨时钟，严禁音轨脱离视频单独残留。

### 2.2 大屏图片加载与内存优化 (Image Optimization)
1. **CDN 智能规格注入**：
   针对 `hdslb.com` / `bili` 图片，卡片类封面自动附加 `@480w_270h_1c.webp` 裁切后缀，头像类自动附加 `@120w_120h_1c.webp`，下载体积缩减 90%；
2. **默认解码降采样**：
   当 `width` 与 `height` 为空时，默认限制 `cacheWidth: 480, cacheHeight: 270`，将单张图片显存占用从 8.3MB 锐降至 0.5MB；
3. **全局图片缓存微调**：
   优化 Flutter `ImageCache` 最大容量与内存配额，保证滚动丝滑无 GC 卡顿。

### 2.3 菜单键（MENU）唤出控制栏交互
在 `TvHomeScreen`、`TvPopularScreen`、`TvPlayerScreen` 等播放页面中，统一拦截 `LogicalKeyboardKey.contextMenu` 与 `LogicalKeyboardKey.selectMenu`，按菜单键直接唤出播放控制面板。

---

## 3. 验收标准与测试契约
1. 冷启动开屏首个视频连续播放 30 秒以上，绝不发生重头播放，音频与视频时钟完全同步；
2. 菜单键（Menu）在纯享与视频播放中均能精准呼出控制浮层；
3. 单元与 Widget 测试覆盖率 100%，无显存溢出与音画时钟抖动。
