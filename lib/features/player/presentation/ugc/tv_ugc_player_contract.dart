import 'package:flutter/foundation.dart';

import '../../../../models/video/play_url_model.dart';
import '../../../../models/video/video_collection_model.dart';
import '../../../../models/video/video_item_model.dart';
import '../../../../models/video/video_part_model.dart';

/// UGC 视频播放结束后的连播方式
enum TvUgcPlayMode {
  sequential('顺序连播'),
  singleLoop('单集循环'),
  pauseAtEnd('播完暂停');

  const TvUgcPlayMode(this.label);
  final String label;
}

/// 底部纵向卡片组列表中的单行卡片组（例如「相关推荐」「UP主更多作品」）
@immutable
class TvUgcCardGroup {
  final String id;
  final String title;
  final List<VideoItemModel> items;

  const TvUgcCardGroup({
    required this.id,
    required this.title,
    required this.items,
  });
}

/// CDN 播放线路候选
@immutable
class TvUgcCdnLine {
  final String label;
  final String url;

  const TvUgcCdnLine({required this.label, required this.url});
}

/// UGC 整页播放器只读渲染数据契约（与具体业务页面彻底解耦）
@immutable
class TvUgcPlayerData {
  final String bvid;
  final int cid;
  final String title;
  final String subtitle;
  final String author;
  final String description;
  final String onlineCount;
  final bool isPlaying;
  final bool isLoading;
  final bool isBuffering;
  final Duration position;
  final Duration duration;
  final double speed;
  final int currentQn;
  final List<VideoQualityItem> qualities;
  final bool hasLike;
  final bool hasDislike;
  final bool hasCoin;
  final bool hasFav;
  final bool hasSubscribeCollection;
  final VideoCollectionModel? ugcSeason;
  final List<VideoPartItem> parts;
  final int currentPartIndex;
  final List<TvUgcCdnLine> cdnLines;
  final int currentCdnIndex;
  final TvUgcPlayMode playMode;
  final List<TvUgcCardGroup> cardGroups;
  final String? error;
  final bool isPreview;
  final String previewHint;
  final String purchaseActionLabel;

  const TvUgcPlayerData({
    this.bvid = '',
    this.cid = 0,
    this.title = '',
    this.subtitle = '',
    this.author = '',
    this.description = '',
    this.onlineCount = '',
    this.isPlaying = false,
    this.isLoading = false,
    this.isBuffering = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.speed = 1.0,
    this.currentQn = 80,
    this.qualities = const [],
    this.hasLike = false,
    this.hasDislike = false,
    this.hasCoin = false,
    this.hasFav = false,
    this.hasSubscribeCollection = false,
    this.ugcSeason,
    this.parts = const [],
    this.currentPartIndex = 0,
    this.cdnLines = const [],
    this.currentCdnIndex = 0,
    this.playMode = TvUgcPlayMode.sequential,
    this.cardGroups = const [],
    this.error,
    this.isPreview = false,
    this.previewHint = '',
    this.purchaseActionLabel = '',
  });

  bool get hasCollection =>
      (ugcSeason != null && ugcSeason!.items.isNotEmpty) || parts.length > 1;
}

/// UGC 整页播放器交互动作契约
class TvUgcPlayerActions {
  final VoidCallback onPlay;
  final VoidCallback onPause;
  final ValueChanged<Duration> onSeekTo;
  final ValueChanged<int> onSeekBySeconds;
  final VoidCallback? onToggleSubscribeCollection;
  final VoidCallback? onToggleLike;
  final VoidCallback? onTriple;
  final VoidCallback? onToggleDislike;
  final VoidCallback? onCoin;
  final VoidCallback? onToggleFav;
  final ValueChanged<int> onSelectQuality;
  final ValueChanged<double> onSelectSpeed;
  final ValueChanged<TvUgcPlayMode> onSelectPlayMode;
  final ValueChanged<int>? onSelectCdnLine;
  final ValueChanged<int>? onSelectPart;
  /// 用户主动在「合集」选集栈中点选某一集时触发（用于切入合集顺序播放状态）；
  /// 未提供时回退至 [onSelectVideo]。
  final ValueChanged<VideoItemModel>? onSelectCollectionVideo;
  final ValueChanged<VideoItemModel> onSelectVideo;
  final VoidCallback? onRetry;
  final VoidCallback? onUnhandledBack;
  final VoidCallback? onOpenPurchase;

  const TvUgcPlayerActions({
    required this.onPlay,
    required this.onPause,
    required this.onSeekTo,
    required this.onSeekBySeconds,
    this.onToggleSubscribeCollection,
    this.onToggleLike,
    this.onTriple,
    this.onToggleDislike,
    this.onCoin,
    this.onToggleFav,
    required this.onSelectQuality,
    required this.onSelectSpeed,
    required this.onSelectPlayMode,
    this.onSelectCdnLine,
    this.onSelectPart,
    this.onSelectCollectionVideo,
    required this.onSelectVideo,
    this.onRetry,
    this.onUnhandledBack,
    this.onOpenPurchase,
  });
}
