import 'package:material_ui/material_ui.dart';

import '../../../../models/video/play_url_model.dart';
import '../../../../models/video/video_item_model.dart';
import '../../../../models/video/video_part_model.dart';
import '../../../bangumi/data/models/bangumi_episode_model.dart';
import '../ugc/tv_ugc_player.dart';
import '../ugc/tv_ugc_player_contract.dart';

/// PGC（番剧 / 电视剧 / 电影 / 纪录片 / 综艺）独立整页播放器
///
/// 按视频类型封装，与 [TvUgcPlayer] 共享完全一致的交互内核：
/// - 左上角纯净剧集标题 + 当前集信息
/// - OK 键三态联动 + 纯享长按 OK 2x>> 倍速 + 长按进度条平滑加速快进快退
/// - 第一排圆形→胶囊（追番/追剧、转发扫码、剧集详情）
/// - 第三排选集（右侧透明 4px 选集栈）、弹幕开关、画质、倍速、设置（播放方式/弹幕/线路）
/// - 底部卡片组展示全部剧集卡片，选集原地切流
class TvPgcPlayer extends StatelessWidget {
  final int seasonId;
  final String seasonTitle;
  final List<BangumiEpisodeModel> episodes;
  final int currentEpIndex;
  final bool isPlaying;
  final bool isLoading;
  final bool isBuffering;
  final Duration position;
  final Duration duration;
  final double speed;
  final int currentQn;
  final List<VideoQualityItem> qualities;
  final String currentPlayUrl;
  final List<String> videoFallbackUrls;
  final int currentCdnIndex;
  final TvUgcPlayMode playMode;
  final String description;
  final String? error;
  final bool renderVideoViewport;
  final FocusNode? canvasFocusNode;
  final bool initialShowControls;
  final ValueChanged<bool>? onOverlayVisibilityChanged;
  final bool isPreview;
  final String previewHint;
  final String purchaseActionLabel;
  final VoidCallback? onOpenPurchase;

  final VoidCallback onPlay;
  final VoidCallback onPause;
  final ValueChanged<Duration> onSeekTo;
  final ValueChanged<int> onSeekBySeconds;
  final ValueChanged<int> onSelectEpisode;
  final ValueChanged<int> onSelectQuality;
  final ValueChanged<double> onSelectSpeed;
  final ValueChanged<TvUgcPlayMode>? onSelectPlayMode;
  final ValueChanged<int>? onSelectCdnLine;
  final VoidCallback onRetry;

  const TvPgcPlayer({
    super.key,
    required this.seasonId,
    required this.seasonTitle,
    required this.episodes,
    required this.currentEpIndex,
    required this.isPlaying,
    required this.isLoading,
    required this.isBuffering,
    required this.position,
    required this.duration,
    this.speed = 1.0,
    required this.currentQn,
    required this.qualities,
    this.currentPlayUrl = '',
    this.videoFallbackUrls = const [],
    this.currentCdnIndex = 0,
    this.playMode = TvUgcPlayMode.sequential,
    this.description = '',
    this.error,
    this.renderVideoViewport = true,
    this.canvasFocusNode,
    this.initialShowControls = false,
    this.onOverlayVisibilityChanged,
    this.isPreview = false,
    this.previewHint = '',
    this.purchaseActionLabel = '',
    this.onOpenPurchase,
    required this.onPlay,
    required this.onPause,
    required this.onSeekTo,
    required this.onSeekBySeconds,
    required this.onSelectEpisode,
    required this.onSelectQuality,
    required this.onSelectSpeed,
    this.onSelectPlayMode,
    this.onSelectCdnLine,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final currentEp =
        (episodes.isNotEmpty && currentEpIndex >= 0 && currentEpIndex < episodes.length)
        ? episodes[currentEpIndex]
        : null;

    final epSubtitle = currentEp != null
        ? (currentEp.longTitle.isNotEmpty
              ? '${currentEp.title} ${currentEp.longTitle}'
              : currentEp.title)
        : '';

    final parts = [
      for (var i = 0; i < episodes.length; i++)
        VideoPartItem(
          cid: episodes[i].cid,
          page: i + 1,
          part: episodes[i].longTitle.isNotEmpty
              ? '${episodes[i].title} ${episodes[i].longTitle}'
              : episodes[i].title,
        ),
    ];

    final episodeCards = [
      for (final ep in episodes)
        VideoItemModel(
          bvid: ep.bvid.isNotEmpty ? ep.bvid : 'ep_${ep.id}',
          cid: ep.cid,
          title: ep.longTitle.isNotEmpty ? '${ep.title} · ${ep.longTitle}' : ep.title,
          pic: ep.cover,
          owner: VideoOwner(mid: seasonId, name: seasonTitle),
        ),
    ];

    final data = TvUgcPlayerData(
      bvid: currentEp?.bvid ?? '',
      cid: currentEp?.cid ?? 0,
      title: seasonTitle.isNotEmpty ? seasonTitle : '正在加载剧集...',
      subtitle: epSubtitle,
      author: epSubtitle,
      description: description.isNotEmpty ? description : epSubtitle,
      onlineCount: '',
      isPlaying: isPlaying,
      isLoading: isLoading,
      isBuffering: isBuffering,
      position: position,
      duration: duration,
      speed: speed,
      currentQn: currentQn,
      qualities: qualities,
      parts: parts,
      currentPartIndex: currentEpIndex,
      cdnLines: [
        if (currentPlayUrl.isNotEmpty)
          TvUgcCdnLine(
            label: '主线路 (${Uri.tryParse(currentPlayUrl)?.host ?? "PGC CDN"})',
            url: currentPlayUrl,
          ),
        for (var i = 0; i < videoFallbackUrls.length; i++)
          TvUgcCdnLine(
            label: '备用线路 ${i + 1} (${Uri.tryParse(videoFallbackUrls[i])?.host ?? "PGC CDN"})',
            url: videoFallbackUrls[i],
          ),
      ],
      currentCdnIndex: currentCdnIndex,
      playMode: playMode,
      cardGroups: [
        if (episodeCards.length > 1)
          TvUgcCardGroup(id: 'pgc_episodes', title: '选集 (${episodes.length})', items: episodeCards),
      ],
      error: error,
      isPreview: isPreview,
      previewHint: previewHint,
      purchaseActionLabel: purchaseActionLabel,
    );

    final actions = TvUgcPlayerActions(
      onPlay: onPlay,
      onPause: onPause,
      onSeekTo: onSeekTo,
      onSeekBySeconds: onSeekBySeconds,
      onSelectQuality: onSelectQuality,
      onSelectSpeed: onSelectSpeed,
      onSelectPlayMode: onSelectPlayMode ?? (_) {},
      onSelectCdnLine: onSelectCdnLine,
      onSelectPart: onSelectEpisode,
      onSelectVideo: (video) {
        final idx = episodes.indexWhere(
          (ep) =>
              (ep.cid > 0 && ep.cid == video.cid) || (ep.bvid.isNotEmpty && ep.bvid == video.bvid),
        );
        if (idx >= 0) {
          onSelectEpisode(idx);
        }
      },
      onRetry: onRetry,
      onOpenPurchase: onOpenPurchase,
    );

    return TvUgcPlayer(
      key: ValueKey('pgc_player_$seasonId'),
      data: data,
      actions: actions,
      renderVideoViewport: renderVideoViewport,
      canvasFocusNode: canvasFocusNode,
      initialShowControls: initialShowControls,
      onOverlayVisibilityChanged: onOverlayVisibilityChanged,
      autoLoadCompanion: false,
    );
  }
}
