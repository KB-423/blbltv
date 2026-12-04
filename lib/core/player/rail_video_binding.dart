import 'package:flutter/widgets.dart';

import '../../models/video/video_item_model.dart';
import '../utils/tv_center_locked_scroll.dart';

/// 推荐/热门视频栏「索引与当前播放视频」高内聚绑定抽象。
///
/// 职责：
/// 1. 以 [activeVideo.bvid] 作为唯一真相，在列表刷新、截断、外部切播时精准重算索引；
/// 2. 统一卡片「播放中」高亮判定与顶部序号展示，彻底杜绝下标漂移导致的误高亮与误操作；
/// 3. 统一处理上下切台边界与导轨居中滚动 + 焦点对齐。
class RailVideoBinding {
  const RailVideoBinding._();

  /// 根据当前播放视频解析其在列表中的真实下标；若不在列表中则返回 `-1`。
  static int resolveIndex(
    List<VideoItemModel> videos,
    VideoItemModel? activeVideo, {
    int? preferredIndex,
  }) {
    if (activeVideo == null || activeVideo.bvid.isEmpty || videos.isEmpty) {
      return -1;
    }

    if (preferredIndex != null &&
        preferredIndex >= 0 &&
        preferredIndex < videos.length &&
        videos[preferredIndex].bvid == activeVideo.bvid) {
      return preferredIndex;
    }

    return videos.indexWhere((v) => v.bvid == activeVideo.bvid);
  }

  /// 判定指定列表项是否正处于播放/加载状态（优先校验 bvid 唯一真相）。
  static bool isCardPlaying(
    VideoItemModel item,
    int index, {
    required VideoItemModel? activeVideo,
    required int currentIndex,
  }) {
    if (activeVideo != null && activeVideo.bvid.isNotEmpty) {
      return item.bvid == activeVideo.bvid;
    }
    return currentIndex >= 0 && index == currentIndex;
  }

  /// 格式化导轨顶部计数 (`x/N`；当播放列表外关联视频时安全展示 `-/N`)。
  static String formatCounter(
    List<VideoItemModel> videos, {
    required VideoItemModel? activeVideo,
    required int currentIndex,
  }) {
    final resolved = resolveIndex(
      videos,
      activeVideo,
      preferredIndex: currentIndex,
    );
    if (resolved >= 0) {
      return '${resolved + 1}/${videos.length}';
    }
    return '-/${videos.length}';
  }

  /// 计算上一条可切换的目标下标；若已到顶部或无有效上一条则返回 `null`。
  static int? previousIndex(
    List<VideoItemModel> videos, {
    required VideoItemModel? activeVideo,
    required int currentIndex,
  }) {
    final resolved = resolveIndex(
      videos,
      activeVideo,
      preferredIndex: currentIndex,
    );
    if (resolved > 0) {
      return resolved - 1;
    }
    return null;
  }

  /// 计算下一条可切换的目标下标；若当前不在列表中且列表非空则返回首项 `0`，已到底则返回 `null`。
  static int? nextIndex(
    List<VideoItemModel> videos, {
    required VideoItemModel? activeVideo,
    required int currentIndex,
  }) {
    if (videos.isEmpty) return null;
    final resolved = resolveIndex(
      videos,
      activeVideo,
      preferredIndex: currentIndex,
    );
    if (resolved < 0) return 0;
    if (resolved + 1 < videos.length) {
      return resolved + 1;
    }
    return null;
  }

  /// 将导轨滚动到目标下标并在目标卡片真正挂载就绪后将焦点对齐到该卡片节点。
  ///
  /// 当从纯享模式或控制遮罩回到列表时传 [jumpFirst] = true：
  /// 立即使用 `jumpTo` 将目标卡片送入视窗，避免 `animateTo` 与单帧 `postFrameCallback`
  /// 竞态导致 `node.context == null` 而落焦失败或回退到第 0 项。
  static void syncScrollAndFocus({
    required ScrollController scrollController,
    required FocusNode Function(int index) nodeForIndex,
    required int targetIndex,
    required bool Function() isMounted,
    double itemExtent = 88.0,
    double additionalLeadingExtent = 0.0,
    bool jumpFirst = false,
    VoidCallback? onSettled,
  }) {
    if (!isMounted() || targetIndex < 0) {
      onSettled?.call();
      return;
    }

    TvCenterLockedScrollHelper.scrollToFocusedItem(
      controller: scrollController,
      index: targetIndex,
      itemExtent: itemExtent,
      additionalLeadingExtent: additionalLeadingExtent,
      animate: !jumpFirst,
    );

    const int maxAttempts = 6;
    void attemptFocus(int attempt) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!isMounted()) return;

        if (jumpFirst) {
          TvCenterLockedScrollHelper.scrollToFocusedItem(
            controller: scrollController,
            index: targetIndex,
            itemExtent: itemExtent,
            additionalLeadingExtent: additionalLeadingExtent,
            animate: false,
          );
        }

        final node = nodeForIndex(targetIndex);
        final ctx = node.context;
        final bool isAttached = ctx != null && ctx.mounted;
        if (isAttached && node.canRequestFocus) {
          if (!node.hasFocus) {
            node.requestFocus();
          }
          TvCenterLockedScrollHelper.scrollToFocusedItem(
            controller: scrollController,
            index: targetIndex,
            itemExtent: itemExtent,
            additionalLeadingExtent: additionalLeadingExtent,
            animate: !jumpFirst,
          );
          onSettled?.call();
          return;
        }

        if (attempt < maxAttempts) {
          attemptFocus(attempt + 1);
        } else {
          onSettled?.call();
        }
      });
    }

    attemptFocus(0);
  }
}
