import 'package:flutter/foundation.dart';

import '../../../../models/video/video_collection_model.dart';
import '../../../../models/video/video_item_model.dart';
import '../../../../models/video/video_part_model.dart';
import 'tv_ugc_player_contract.dart';

/// 统一播放顺序队列状态机（与所在页面无关，只由「是否有外部列表」与「当前稿件类型/用户选集行为」决定）
enum TvPlaybackQueueMode {
  /// 外部列表顺序模式（如推荐流、热门流默认状态）：播完自动切列表下一条
  feedList,

  /// 合集 / 多分P 顺序模式（独立播放含合集稿件时默认进入；或推荐/热门中用户主动点击合集选集后切入）
  collection,

  /// 单稿件自动推荐模式（无外部列表且非合集，或合集播完后衔接）：播完自动续播「相关推荐」首条未播视频
  singleRelated,
}

/// 播放完毕后的下一步决策结果
sealed class TvPlaybackNextAction {
  const TvPlaybackNextAction();
}

/// 单集循环：原地回到 00:00 重播当前视频
class TvPlaybackNextLoopCurrent extends TvPlaybackNextAction {
  const TvPlaybackNextLoopCurrent();
}

/// 切换当前稿件的下一个分P
class TvPlaybackNextPart extends TvPlaybackNextAction {
  final int partIndex;
  const TvPlaybackNextPart(this.partIndex);
}

/// 切换外部列表（推荐/热门）的下一条
class TvPlaybackNextFeedIndex extends TvPlaybackNextAction {
  final int feedIndex;
  const TvPlaybackNextFeedIndex(this.feedIndex);
}

/// 外部列表（推荐/热门）已播至本页末尾且仍有更多页，请求加载下一页并续播
class TvPlaybackNextLoadMoreFeed extends TvPlaybackNextAction {
  const TvPlaybackNextLoadMoreFeed();
}

/// 切换到指定目标稿件（合集下一集，或相关推荐首条未播视频）
class TvPlaybackNextVideo extends TvPlaybackNextAction {
  final VideoItemModel video;
  final bool fromCollection;
  const TvPlaybackNextVideo(this.video, {this.fromCollection = false});
}

/// 无可播下一条
class TvPlaybackNextNone extends TvPlaybackNextAction {
  const TvPlaybackNextNone();
}

/// 跨原地切流会话共享的「已播稿件去重集合」，防止自动连播相关推荐出现 A → B → A 死循环。
class TvPlaybackSessionHistory {
  TvPlaybackSessionHistory._();

  static final List<String> _recentPlayedBvids = <String>[];
  static const int _maxSize = 50;

  static void recordPlayed(String bvid) {
    if (bvid.isEmpty) return;
    _recentPlayedBvids.remove(bvid);
    _recentPlayedBvids.add(bvid);
    if (_recentPlayedBvids.length > _maxSize) {
      _recentPlayedBvids.removeAt(0);
    }
  }

  static Set<String> get playedSet => Set<String>.unmodifiable(_recentPlayedBvids);

  @visibleForTesting
  static void clearForTest() => _recentPlayedBvids.clear();
}

/// 统一播放顺序决策器（纯函数，覆盖推荐/热门/搜索/历史/合集/单稿件全部场景）
class TvPlaybackQueueResolver {
  TvPlaybackQueueResolver._();

  /// 计算初始队列模式：
  /// - 有外部列表（推荐/热门）默认进入 [TvPlaybackQueueMode.feedList]
  /// - 无外部列表（搜索/历史/独立稿件）：若本身是合集或多分P进入 [TvPlaybackQueueMode.collection]，否则 [TvPlaybackQueueMode.singleRelated]
  static TvPlaybackQueueMode resolveInitialMode({
    required bool hasFeedList,
    required bool hasCollection,
  }) {
    if (hasFeedList) return TvPlaybackQueueMode.feedList;
    if (hasCollection) return TvPlaybackQueueMode.collection;
    return TvPlaybackQueueMode.singleRelated;
  }

  /// 当前视频播完时，根据播放方式与队列模式计算下一步动作
  static TvPlaybackNextAction resolveNextOnCompleted({
    required TvUgcPlayMode playMode,
    required TvPlaybackQueueMode queueMode,
    required String currentBvid,
    int currentFeedIndex = -1,
    int feedLength = 0,
    bool hasMoreFeed = false,
    List<VideoPartItem> parts = const [],
    int currentPartIndex = 0,
    VideoCollectionModel? ugcSeason,
    List<VideoItemModel> relatedVideos = const [],
    Set<String> playedBvids = const {},
  }) {
    // 1. 单集循环优先级最高，覆盖一切队列模式
    if (playMode == TvUgcPlayMode.singleLoop) {
      return const TvPlaybackNextLoopCurrent();
    }

    // 1.5 播完暂停模式：不自动续播任何视频或分 P
    if (playMode == TvUgcPlayMode.pauseAtEnd) {
      return const TvPlaybackNextNone();
    }

    // 2. 外部列表模式（推荐/热门未主动切入合集时）
    if (queueMode == TvPlaybackQueueMode.feedList) {
      if (currentFeedIndex >= 0 && currentFeedIndex + 1 < feedLength) {
        return TvPlaybackNextFeedIndex(currentFeedIndex + 1);
      }
      if (hasMoreFeed) {
        return const TvPlaybackNextLoadMoreFeed();
      }
      return _pickFirstUnplayedRelated(
        relatedVideos: relatedVideos,
        currentBvid: currentBvid,
        playedBvids: playedBvids,
      );
    }

    // 3. 合集 / 多分P 顺序模式
    if (queueMode == TvPlaybackQueueMode.collection) {
      // 优先多 P 顺序
      if (parts.length > 1 && currentPartIndex + 1 < parts.length) {
        return TvPlaybackNextPart(currentPartIndex + 1);
      }
      // 其次 ugc_season 合集顺序
      if (ugcSeason != null && ugcSeason.items.isNotEmpty) {
        final idx = ugcSeason.items.indexWhere((v) => v.bvid == currentBvid);
        if (idx >= 0 && idx + 1 < ugcSeason.items.length) {
          return TvPlaybackNextVideo(
            ugcSeason.items[idx + 1],
            fromCollection: true,
          );
        }
      }
      // 合集已播至最后一集：衔接相关推荐首条未播视频
      return _pickFirstUnplayedRelated(
        relatedVideos: relatedVideos,
        currentBvid: currentBvid,
        playedBvids: playedBvids,
      );
    }

    // 4. 单稿件模式：直接续播相关推荐首条未播视频
    return _pickFirstUnplayedRelated(
      relatedVideos: relatedVideos,
      currentBvid: currentBvid,
      playedBvids: playedBvids,
    );
  }

  static TvPlaybackNextAction _pickFirstUnplayedRelated({
    required List<VideoItemModel> relatedVideos,
    required String currentBvid,
    required Set<String> playedBvids,
  }) {
    for (final v in relatedVideos) {
      if (v.bvid.isEmpty || v.bvid == currentBvid) continue;
      if (playedBvids.contains(v.bvid)) continue;
      return TvPlaybackNextVideo(v, fromCollection: false);
    }
    // 若相关推荐全部都在已播历史中，兜底取第一条非当前视频
    for (final v in relatedVideos) {
      if (v.bvid.isNotEmpty && v.bvid != currentBvid) {
        return TvPlaybackNextVideo(v, fromCollection: false);
      }
    }
    return const TvPlaybackNextNone();
  }
}
