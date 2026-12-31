---
name: media3-decode-render-alignment-doc
description: 新增 Media3 硬件解码与渲染对齐契约 Spec 文档，并同步更新 AGENTS.md 第 9 节播放器规范
---

# PLAN_20261231_MEDIA3_DECODE_RENDER_ALIGNMENT_DOC

## 1. 修改了什么

1. **新增规格文档** `docs/specs/SPEC_MEDIA3_DECODE_AND_RENDER_ALIGNMENT.md`：
   - 汇总 4 次联发科电视花屏/绿屏/重影问题的分层根因（选轨硬解步长层 vs `SurfaceView` 硬件直通层）。
   - 固化 Dart 选轨层（`w % 128 != 0 || h % 8 != 0`）与 Kotlin 渲染层（标准 TV 分辨率及 HDR 走 `SurfaceView`、非标准 SDR 回退预挂载 `View.GONE` 的 `TextureView` + 切换重建 `ExoPlayer` + SAR/偶数像素布局）两道防线契约。
   - 记录已评估但不采用的方案（GPU 补边回 `SurfaceView`、`View.INVISIBLE`/`alpha=0f` 预热）及 `adb screencap` / `dumpsys gfxinfo` 排障验收标准。
2. **同步更新 `AGENTS.md` 与 `README.md`**：
   - 补全 `AGENTS.md` 第 9 节第 5 条，纳入垂直 8 像素对齐、非标准 SDR 自动回退 `TextureView`、偶数像素矩形对齐规则并关联新 Spec。
   - 在 `README.md`「原生 Media3 硬件解码协同」条目末尾补充指向 `docs/specs/SPEC_MEDIA3_DECODE_AND_RENDER_ALIGNMENT.md` 的文档链接。

## 2. 为什么修改

- 将已落地的解码与渲染对齐方案及架构取舍沉淀为正式 Spec 与开发规范，避免后续迭代误改白名单、破坏 `View.GONE` 预挂载或重复踩联发科直通层坑。

## 3. 验证结果与遗留事项

- 文档变更不涉及业务代码逻辑；已确认 `docs/specs/` 命名与现有 Spec 风格一致、`AGENTS.md` 精确更新无冗余改动。
