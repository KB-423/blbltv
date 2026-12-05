# SPEC_PLAYER_4K_STUTTER_DIAGNOSIS

> **文档标识**：`SPEC-PLAYER-4K-STUTTER-DIAGNOSIS`
> **生效模块**：`TvMedia3PlayerManager`、Media3 播放内核、播放诊断遥测
> **目标设备**：MiTV-MFFU0，Android 14，1920×1080 60Hz 面板

---

## 1. 问题与目标

用户反馈视频越播放到后段卡顿越频繁。其他应用可正常播放 4K 内容，因此不能直接把
问题归因为设备不具备 4K 解码能力。本规范要求先在最终 APK 的真实 Media3 路径中定位
卡顿发生在哪一段：

1. 网络加载是否持续停滞；
2. MediaCodec/Codec2 是否无法持续输出解码帧；
3. 解码帧是否因 Surface/合成链路无法及时提交；
4. Flutter 状态层是否存在随播放时长增长的重建或资源累积。

## 2. 诊断契约

1. 记录实际视频轨道：mime、codecs、宽高、帧率、码率。
2. 记录实际解码器名称、初始化耗时、输入格式切换。
3. 记录网络加载字节数、加载耗时、带宽估计、加载错误。
4. 记录 `DecoderCounters`：输入、输出、跳过、丢弃、最大连续丢弃、帧处理偏移。
5. 记录缓冲、播放状态、当前位置和首帧状态。
6. 记录音频 underrun 和 codec 错误。
7. 日志不得包含完整带鉴权参数的播放 URL，只允许记录 host 和轨道信息。

## 3. 根因判定标准

- **网络为主因**：加载长时间无完成、带宽低于码率、持续 load error，同时缓冲耗尽。
- **解码为主因**：网络仍持续完成/缓冲充足，但输入或输出计数停滞、droppedBufferCount
  持续增长、VideoFrameProcessingOffset 持续扩大。
- **Surface/合成为主因**：解码器持续产出，但 Surface frame gap 明显超预算。
- **Flutter 状态为主因**：应用堆内存、UI 帧耗时或 provider 发布频率随时长增长。

## 4. 验收

- [x] 同一视频完成 4K60 与 1080P60 A/B。
- [x] 日志能区分网络、解码器、Surface 与 UI。
- [x] 定位到可复现的根因或排除项，并保留最小修复方案。

## 5. 实机诊断结论

测试设备为 `MiTV-MFFU0`（Android 14，MT9655，1920×1080 60Hz 面板），测试片源为
`BV1R1e4zKEh1`。

### 5.1 4K60 证据

- 视频由 `c2.mtk.hevc.decoder` 硬解，解码器最大能力为 `3840×2160`。
- SurfaceFlinger 实际输出为 `3840×2176 @59.938fps`，正常帧间隔约 `16.68ms`。
- 未出现视频 codec error、音频 underrun 或持续丢帧。正常区间每 5 秒约提交 299 帧。
- `upos-sz-mirrorcos.bilivideo.com` 分别在 12:09:23、12:09:50、12:10:30、
  12:11:23 返回 `java.net.ProtocolException: unexpected end of stream`。
- 每次断流前后，显示层出现约 `9.7–9.9 秒`的整帧停顿；断流发生时缓冲仅剩
  `8.4–19.1 秒`。

### 5.2 1080P60 对照

- 同一片源切换为 1080P60 后连续播放 90 秒。
- SurfaceFlinger 输出为 `1920×1152 @59.938fps`，每 5 秒约提交 299 帧，
  最大帧间隔约 `34ms`。
- 对照窗口内没有出现 CDN load error 或整帧停顿。

### 5.3 根因

卡顿发生在 **网络数据链路**，不是 4K 解码能力、Surface 合成或 Flutter 构建：
4K 高码率流被固定到单一 CDN 主机后，连接被中途截断，ExoPlayer 只能重连；
重连完成前缓冲耗尽，形成数秒级画面冻结。

当前 `VideoUrlResolver.resolveUrl` 优先选择 `baseUrl`，只要它不是 MCDN/PCDN
就直接返回，导致可用的 `backupUrl`（通常是更稳定的 upgcxcode 地址）没有参与首选；
同时只向下游传递一个地址，连接失败时没有跨 CDN 主机切换能力。

最小修复方向：

1. 优先选择有效的非 MCDN/PCDN `backupUrl`，再回退到 `baseUrl`。
2. 保留全部候选音视频地址，在 `unexpected end of stream` 后跨主机重试和续传。
3. 修复完成前，不应通过降低 4K 目标画质或增加假数据掩盖真实网络错误。

## 6. CDN 多候选与续传修复契约

### 6.1 业务目标与触发条件

同一音视频 DASH 轨道会同时携带 `baseUrl` 与 `backupUrl`。播放内核必须在两类时机使用
候选地址：

1. 首次打开轨道时，优先使用有效且非 MCDN/PCDN 的 `backupUrl`；
2. 任一 HTTP 数据源在 `open` 或 `read` 阶段抛出网络异常时，切换到下一候选地址。

### 6.2 作用域与边界

- 作用域仅限当前选中的同一音视频轨道，不跨清晰度、不跨编码格式。
- 视频与音频分别维护自己的候选列表，不共享失败状态。
- 候选地址必须来自本次真实 `playurl` 响应；不得拼接假域名、假路径或本地占位流。
- 全部候选均失败时，必须把真实 IOException 交给 Media3/Riverpod 错误链，不静默降级。

### 6.3 交互与焦点契约

- CDN 切换发生在 Media3 Loader 线程，不重建 ExoPlayer、不重挂 Surface、不改变画质。
- 切换前已经读取的字节数必须作为下一次 HTTP Range 的起点，禁止回到轨道 0 秒。
- 切换期间保持当前焦点、控制栏状态和 UI 播放状态；成功续传后画面继续，不出现整页加载。

### 6.4 互斥、清理与验收

- 每轮候选尝试只能存在一个活动 `HttpDataSource`；切换前必须关闭旧实例。
- 不得为每次失败创建永久 Timer、监听器或未释放的 DataSource。
- 单元测试必须覆盖候选排序、去重、MCDN 清洗和空结果。
- 真机验收必须在同一 4K60 片源连续播放至少 2 分钟，禁止再次出现
  `unexpected end of stream` 导致的 9 秒级整帧停顿。
