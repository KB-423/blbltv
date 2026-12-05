---
name: PLAN_20261205_MEDIA3_BLACK_SCREEN_FIX
description: 修复 Media3 原生 SurfaceView 被非 HDR 播放器不透明 Scaffold 覆盖，导致直播、频道和历史视频仅剩声音的黑屏问题。
---

# Media3 仅声音黑屏修复

## 修改内容

1. 普通点播、直播和番剧播放器根 Scaffold 背景统一改为透明，始终让下层原生
   Media3 SurfaceView 透出。
2. 移除直播页面对已经无意义的 HDR 背景分支判断。
3. 在普通、直播、番剧播放器测试中增加透明宿主断言。

## 为什么修改

Media3 已统一使用透明 FlutterView 下方的原生 `SurfaceView` 输出画面。旧播放器
仍保留早期 HDR 专用逻辑：仅 `isHdrSurfaceActive` 为真时 Flutter 背景才透明，
普通 SDR 和直播则使用不透明黑色背景。该黑色 Scaffold 正好覆盖在原生 SurfaceView
上方，因此音频正常播放但视频区域完全不可见。

## 验证

- 普通播放器、直播播放器、番剧播放器透明宿主断言通过。
- Media3 单例内核、全局播放器封装与生命周期定向测试通过。
- 完整 Flutter 测试套件 183 项通过。
- `dart analyze` 无错误；仅保留仓库既有的 Material 导入迁移提示。
