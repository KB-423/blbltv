---
name: player-4k-stutter-root-cause
description: 在真实 Media3 路径中加入解码、网络、缓冲、丢帧与 Surface 诊断，定位 4K60 后段卡顿根因。
---

# PLAN_20261205_PLAYER_4K_STUTTER_ROOT_CAUSE

## 修改原因

现有调试遥测把丢帧和渲染帧率固定为 0，无法解释 4K60 长时间播放后逐渐加重的卡顿。
已确认同一电视上 1080P60 稳定、4K60 出现长时解码队列阻塞，但仍需区分网络、MediaCodec、
Surface 和 Flutter 状态四条路径，避免把硬件能力误判为根因。

## 实施内容

1. 在 `TvMedia3PlayerManager` 接入 Media3 `AnalyticsListener`。
2. 记录视频/音频格式、实际解码器、码率、帧率、加载字节和带宽。
3. 每 5 秒记录真实 `DecoderCounters`、缓冲、状态、位置和帧处理偏移。
4. 记录音频 underrun、codec error 和 load error。
5. 构建安装后使用同一视频分别复现 4K60 与 1080P60 并对比。

## 验证

1. 4K60 播放至少覆盖到问题明显出现。
2. 1080P60 播放使用相同时长作为对照。
3. 结合 logcat、SurfaceFlinger、Codec2 指标区分根因。

## 诊断结果

已在 `MiTV-MFFU0`（Android 14，MT9655）上完成同一片源 `BV1R1e4zKEh1` 的 A/B：

1. 4K60 使用 `c2.mtk.hevc.decoder`，Surface 实际输出
   `3840×2176 @59.938fps`。正常帧间隔约 `16.68ms`，解码器无 codec error，
   音频 underrun 为 0。
2. `upos-sz-mirrorcos.bilivideo.com` 在 12:09:23、12:09:50、12:10:30、
   12:11:23 反复返回 `java.net.ProtocolException: unexpected end of stream`。
   断流时缓冲为 `8.4–19.1 秒`，对应 SurfaceFlinger 出现约 `9.7–9.9 秒`
   的整帧停顿。
3. 同片源切到 1080P60 后连续播放 90 秒，输出为
   `1920×1152 @59.938fps`，每 5 秒约 299 帧，最大帧间隔约 `34ms`，
   对照窗口内无 CDN load error。

## 根因与后续最小修复

根因是 4K 高码率流在单一不稳定 CDN 连接上的反复截断。当前
`VideoUrlResolver.resolveUrl` 先选 `baseUrl`，再选 `backupUrl`，并只保存一个 URL；
本次实际被固定到断流的 `upos-sz-mirrorcos` 主机。

后续修复应优先使用有效 `backupUrl`，并把全部候选地址保留给 Media3，
在网络流中途结束后跨 CDN 主机重试和续传。本次仅完成根因定位与真机证据采集，
尚未修改生产播放策略。
