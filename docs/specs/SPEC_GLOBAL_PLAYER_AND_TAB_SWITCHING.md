# SPEC-002: 全局单实例播放器统一调度、音画同步与多租户切页防卡死契约

> **文档标识**：`SPEC-002-GLOBAL-PLAYER-AND-TAB-SWITCHING`  
> **生效模块**：`GlobalPlayerManager`, `TvPlayerEngineHelper`, `RecommendPlayerNotifier`, `PopularPlayerNotifier`, `TvCategoryBar`, `GlobalTvVideoSurface`  
> **遵循规范**：`AGENTS.md` 第 6 节（需求工程、交互契约与作用域边界规范）

---

## 1. 痛点定位与根本原因分析

### 痛点 1：视频流已在播放中，按 OK 再次播放导致二次网络拉流与音画严重不同步
* **根因**：
  1. `TvRecommendRail` 与 `TvPopularRail` 在卡片点击时盲目调用 `playAt(index)`，未校验该视频是否已在播放中。
  2. 即使同一个视频已经在播放，底层依然发起新的 `fetchPlayUrl` 并重新调用 `p.open()`。
  3. 在 MPV 加载独立 DASH 音频流时：未清理旧音频轨道 (`audio-files`)，且外部请求未携带合规防盗链 Header (`http-header-fields`)，导致重新播放时视频先起播、音频被 CDN 延迟或限流，造成灾难性的**音画不同步**。
* **契约与应对**：
  1. **播放器封装层对外暴露统一幂等播放函数**：
     - 若当前已在播放该视频：禁止重复拉流与重开解码器，按 OK 仅响应播放/暂停（`togglePlay`）；
     - 若显式要求原点重播：底层统一通过 `seek(Duration.zero)` 实现，严禁摧毁解码管线。
  2. **DASH 独立音视频同步硬核防线**：
     - 换流前必须在第 0 毫秒调用 `platform.setProperty('audio-files', '')` 彻底洗掉旧音轨；
     - 注入全局 `http-header-fields`（含 B 站防盗链 Referer 与 User-Agent），确保外部音轨下载享受同等待遇；
     - 采用 `Media(..., start: startPosition)` 原生对齐起播，维持 `video-sync: audio` 时钟基准。

### 痛点 2：推荐切换到热门再切换回推荐卡死（CUDA libswscale 崩溃与焦点丢失）
* **根因**：
  1. **CUDA 显存截图导致 libmpv 崩溃**：
     在开启硬件加速（Linux 桌面 CUDA / Android MediaCodec）时，`pauseAndCaptureCurrentSession()` 试图通过 `p.screenshot(format: 'image/jpeg')` 抓取定格快照。由于 GPU 显存格式（`cuda`）不被 CPU `libswscale` 转换库支持，抛出致命错误：
     `Input image format cuda not supported by libswscale.` -> `libswscale initialization failed.` -> `Error when converting image.`
     导致 libmpv 解码管线锁死，且全局状态被污染为持久错误，视频视窗彻底拒绝渲染画面。
  2. **顶部导航栏非推荐 Tab 缺乏持久 FocusNode 导致焦点丢失**：
     `TvCategoryBar` 中仅为“推荐”分配了 `_recommendFocusNode`，“热门”、“直播”、“频道”、“番剧”均传递 `focusNode: null`。切页时内部节点随组件被销毁，导致焦点脱落到 `UnmountedWidget`，造成 `primaryFocus == null`。
* **契约与应对**：
  1. **彻底废除危险的 `p.screenshot()`**：
     切页与换流时统一采用零成本、高保真的高清封面图（`coverUrl`）作为过渡底图，100% 根除 libswscale 显存格式转换崩溃。
  2. **分类栏全量持久 FocusNode 矩阵**：
     `TvCategoryBar` 为直播、推荐、热门、频道、番剧 5 个 Tab 全部创建生命周期稳定的持久 `FocusNode`，路由切换与返回时精准复原焦点，绝不丢失焦点。

---

## 2. 详细接口设计与生命周期

```mermaid
sequenceDiagram
    participant User as 用户遥控器
    participant Rail as TvRecommendRail / TvPopularRail
    participant Manager as GlobalPlayerManager (全局单例)
    participant Engine as MPV (Native Engine)

    User->>Rail: 在正在播放的卡片按 OK
    Rail->>Manager: playVideo(targetVideo)
    alt 已经是当前正在播放的视频
        Manager-->>Rail: 命中幂等保护，仅执行 togglePlay() 或保持播放
        Note over Manager,Engine: 零网络请求，零解码器重启，绝对杜绝音画不同步！
    else 切换为新视频
        Manager->>Engine: setProperty('audio-files', '') 彻底洗去旧音轨
        Manager->>Engine: setProperty('http-header-fields', 'Referer: ...') 注入防盗链
        Manager->>Engine: setProperty('audio-files', safeAudioUrl) 挂载新音轨
        Manager->>Engine: open(Media(videoUrl, start: lastPos)) 严密时钟对齐起播
    end
```

---

## 3. 验收标准与测试用例

- [ ] **用例 1 (已播放视频按 OK 幂等性)**：
  视频处于播放中，再次在当前卡片按确定键 (OK)，**绝不重新发起网络请求，绝不重开解码器，音画完全保持同步**。
- [ ] **用例 2 (切页防卡死与无 CUDA 报错)**：
  在“推荐”播放视频，遥控器移入顶栏切换到“热门”，再从“热门”切换回“推荐”，**零崩溃、零 CUDA libswscale 报错，流畅换流起播**。
- [ ] **用例 3 (分类栏焦点稳定不丢失)**：
  在顶栏分类 Tab 之间左右移动与回退，**主焦点始终稳固留在活动 Tab 上，`primaryFocus` 永不为 null**。
