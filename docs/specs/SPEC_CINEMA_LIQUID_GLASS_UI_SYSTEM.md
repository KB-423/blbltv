# SPEC-012: Cinema Liquid Glass v2 统一大屏视觉体系规范

> **规范状态**：已被 `SPEC_TV_SPATIAL_UI_V3.md` 的 **F · Soft Editorial** 方案取代。
> **适用版本**：Bili for TV 1.1.0+  
> **关联规范**：SPEC-001 (遥控交互)、SPEC-004 (`Animated*` 动效与 10-foot UI)、SPEC-010 (纯享切台与居中锁定)

> 本文件仅保留为旧版液态玻璃视觉的历史参考。新开发不得再据此恢复重玻璃面板、三列历史网格或旧英文眉题；
> 颜色、圆角、焦点面、自发光、历史节目行与逐页电视布局以 `SPEC_TV_SPATIAL_UI_V3.md` 为准。

---

## 1. 业务目标与视觉诊断

### 1.1 历史遗留痛点
1. **焦点语义撕裂**：顶部导航、分类 Tab、历史卡片、搜索按钮与设置页各自使用粉色描边、粉色渐变实底、蓝色外发光或硬白边，缺乏统一 10-foot 焦距识别语言；
2. **双行套娃胶囊拥挤**：顶栏一二行堆砌大量灰白边圆角胶囊框，信息密度高但空间局促、缺乏大屏通透感；
3. **卡片“盒子感”过重**：卡片外层包裹不透明或重渐变边框盒子，4 列网格视觉碎裂且角标贴纸互相遮挡；
4. **多品牌强色互抢**：`biliPink`、`biliBlue`、`vipGold`、橙红热搜徽章在同一页面高频冲撞。

### 1.2 核心设计原则（Cinema Liquid Glass v2）
1. **统一单一基底**：深邃影院黑曜石 `#05060A` → `#0C0E17` 微弱深空渐隐底色，拒绝廉价冷蓝灰底块；
2. **克制唯一主焦点语言**：
   - **卡片类元素**：「无边框 `16:9` 纯净圆角大片 (`14px`) + 静态微弱高光内边 (`10% White`)」；获焦时整体 `1.045x` 轻盈上抬 + **`2px` 纯白微光边框 + 柔和白色漫反射阴影光晕**；标题与次要元信息置于缩略图下方无框留白排布；
   - **胶囊/按钮/Tab 类元素**：静息态为轻透液态玻璃 (`8%~12% White`) 或纯文字；选中态为 `14% White` 液态玻璃芯片；获焦态统一反转为 **实心象牙纯白 (`#F7F8FC`) + 黑色文字 + 柔和白光晕**；
   - **非全页强色清场**：移除搜索/设置/卡片上的高饱和 `biliBlue` 与大面积 `biliPinkGradient`，品牌色仅作细微播放状态点缀（直播红点 / 精选微小标识）。
3. **降密大气排版**：
   - 二级网格页面（观看历史、全站搜索、频道内容）统一采用 **3 列宽松 `16:9` 大剧照网格**，扩大水平安全留白（56px / 48px）；
   - 观看历史移除左下角“看到 XX%”黑底贴纸，改为 **封面底缘 `3.5px` 纯白发光进度条** + 下方副标题展示百分比；
   - 播放器控制栏采用贴合底缘的通透影院渐变、宽幅纯白发光进度轨与统一玻璃胶囊操作按钮。

---

## 2. 作用域边界与交互不变性红线 (Scope & Invariants)

- **严格只改视觉表达与布局密度，绝不破坏既有 `core/tv_focus` 与测试契约**：
  1. 保留全部 `TvFocusId`（`navLive`、`navRecommend`、`navPopular`、`navChannel`、`navBangumi`、`topSearch`、`topHistory`、`topAvatar`、`regionHomeRail`、`regionPopularRail`、`regionSearchGrid`、`playerControls`、`playerCanvas` 等）与 `onDirection` 跳转逻辑；
  2. 保留 `TvRecommendRail` / `TvPopularRail` 的固定项高与 `TvCenterLockedScrollHelper` 居中锁定契约、持久 `FocusNode` 缓存与 Timer 灭活机制；
  3. 全量状态切换样式变更严格使用 `AnimatedContainer`、`AnimatedScale`、`AnimatedOpacity`、`AnimatedDefaultTextStyle`、`AnimatedSize`（200ms–280ms，`Curves.easeOutCubic`）；
  4. 保留既有关键文案标识符（如 `'个人中心'`、`'观看历史'`、`'我的收藏'`、`'我的追番'`、`'推荐视频流'`、`'全站热门榜'`、`'全站搜索'`、`'搜索'`、`'探索精彩视频'`、`vipLabelText` 等），保证自动化测试与无障碍可读性。
