---
name: player-cdn-failover-fix
description: 修复 4K60 单 CDN 断流卡顿，优先稳定备用地址并在网络中断后跨主机续传。
---

# PLAN_20261205_PLAYER_CDN_FAILOVER_FIX

## 修改原因

实机证据已定位 `upos-sz-mirrorcos.bilivideo.com` 在 4K60 播放中反复返回
`unexpected end of stream`，对应 9 秒级 Surface 整帧停顿。现有解析器优先 `baseUrl`
且只向下游传递一个地址，Media3 无法在单一连接损坏后切换备用 CDN。

## 实施内容

1. 将 URL 解析扩展为有序候选列表：有效 `backupUrl` 优先，`baseUrl` 次之，MCDN
   地址清洗后作为最后回退，并去重。
2. 将视频、音频候选列表从 `VideoPlayInfo`、`PlaybackSession` 传到原生 Media3。
3. 新增 Media3 `DataSource` 故障切换实现；读取中断时关闭旧连接，保留已读字节偏移，
   从下一候选地址继续 HTTP Range。
4. 记录 CDN 切换的主机名与偏移，不记录带鉴权参数的完整 URL。
5. 增加 Dart 单元测试覆盖候选顺序、去重、MCDN 清洗和无候选场景。

## 验证

1. `dart format`、静态分析与相关测试通过。
2. 构建并安装 Android APK，确认 Kotlin/Media3 编译通过。
3. 同一 `BV1R1e4zKEh1` 4K60 片源连续播放至少 2 分钟。
4. 检查 logcat 不再出现由单一 CDN 断流造成的 9 秒级停顿；SurfaceFlinger 正常帧间隔
   维持约 16.68ms。
