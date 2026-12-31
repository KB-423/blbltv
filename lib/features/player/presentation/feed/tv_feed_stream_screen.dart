import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../models/video/video_item_model.dart';
import '../../../../widgets/tv_status_view.dart';
import '../../../home/presentation/providers/recommend_player_state.dart';
import '../tv_media_dispatcher.dart';
import '../ugc/tv_ugc_player.dart';
import '../ugc/tv_ugc_player_contract.dart';
import 'tv_feed_stream_player_notifier.dart';

typedef TvFeedChannelHudBuilder = Widget Function(
  BuildContext context,
  VideoItemModel currentVideo,
  int currentIndex,
  bool isPlaying,
);

/// 推荐页 / 热门页共享的全屏视频流播放屏幕壳。
///
/// 统一托管生命周期恢复/停播、纯享态焦点自愈、菜单键控制栏、`TvUgcPlayer` 接入、
/// 切台微型 HUD 与左侧悬浮导轨动画；业务页只需注入数据源、导轨与 HUD 样式。
class TvFeedStreamScreen extends ConsumerStatefulWidget {
  final ProviderListenable<List<VideoItemModel>> videosProvider;
  final ProviderListenable<bool> isFeedLoadingProvider;
  final ProviderListenable<String?> feedErrorProvider;
  final ProviderListenable<RecommendPlayerState> playerProvider;
  final ProviderListenable<int> currentIndexProvider;
  final TvFeedStreamPlayerNotifier Function(WidgetRef ref) readPlayerNotifier;
  final VoidCallback Function(WidgetRef ref) readRefresh;

  final String focusDebugLabel;
  final String logTag;
  final String loadingMessage;
  final String pureFocusKey;
  final String ugcPlayerKey;
  final String railKey;
  final String channelHudKey;
  final Duration channelHudDuration;
  final double channelHudLeftOffset;
  final Widget rail;
  final TvFeedChannelHudBuilder channelHudBuilder;

  const TvFeedStreamScreen({
    super.key,
    required this.videosProvider,
    required this.isFeedLoadingProvider,
    required this.feedErrorProvider,
    required this.playerProvider,
    required this.currentIndexProvider,
    required this.readPlayerNotifier,
    required this.readRefresh,
    required this.focusDebugLabel,
    required this.logTag,
    required this.loadingMessage,
    required this.pureFocusKey,
    required this.ugcPlayerKey,
    required this.railKey,
    required this.channelHudKey,
    required this.rail,
    required this.channelHudBuilder,
    this.channelHudDuration = const Duration(milliseconds: 1800),
    this.channelHudLeftOffset = 0,
  });

  @override
  ConsumerState<TvFeedStreamScreen> createState() => _TvFeedStreamScreenState();
}

class _TvFeedStreamScreenState extends ConsumerState<TvFeedStreamScreen> {
  late final FocusNode _playerFocusNode =
      FocusNode(debugLabel: widget.focusDebugLabel);

  bool _showChannelHUD = false;
  Timer? _channelHudTimer;
  TvFeedStreamPlayerNotifier? _playerNotifier;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.readPlayerNotifier(ref).resumePlayback();
      }
    });
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.contextMenu ||
            event.logicalKey == LogicalKeyboardKey.keyF)) {
      final playerState = ref.read(widget.playerProvider);
      if (!playerState.isPurePlayback && !playerState.showControls) {
        widget.readPlayerNotifier(ref).openControls();
        return true;
      }
      return false;
    }
    return false;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _playerNotifier = widget.readPlayerNotifier(ref);
  }

  @override
  void dispose() {
    _channelHudTimer?.cancel();
    _playerFocusNode.dispose();
    final notifier = _playerNotifier;
    if (notifier != null) {
      unawaited(
        Future<void>.microtask(notifier.pauseAndStopAudio).catchError(
          (Object error, StackTrace stack) {
            debugPrint('[${widget.logTag}] 停止播放器失败: $error');
          },
        ),
      );
    }
    super.dispose();
  }

  void _triggerChannelHUD() {
    _channelHudTimer?.cancel();
    setState(() {
      _showChannelHUD = true;
    });
    _channelHudTimer = Timer(widget.channelHudDuration, () {
      if (mounted) {
        setState(() {
          _showChannelHUD = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final videos = ref.watch(widget.videosProvider);
    final isFeedLoading = ref.watch(widget.isFeedLoadingProvider);
    final feedError = ref.watch(widget.feedErrorProvider);
    final playerState = ref.watch(widget.playerProvider);
    final isPurePlayback = playerState.isPurePlayback;
    final showControls = playerState.showControls;
    final currentVideo = playerState.currentVideo;
    final currentIndex = ref.watch(widget.currentIndexProvider);
    final notifier = widget.readPlayerNotifier(ref);

    // 稿件伴随业务统一交由 TvUgcPlayer 内置 ugcVideoCompanionProvider 单源驱动；
    // 仅当外部状态显式注入（如测试桩）时透传。
    final ugcCardGroups = <TvUgcCardGroup>[
      if (playerState.relatedVideos.isNotEmpty)
        TvUgcCardGroup(
          id: 'related',
          title: '相关推荐',
          items: playerState.relatedVideos,
        ),
      if (playerState.upWorks.isNotEmpty)
        TvUgcCardGroup(
          id: 'up_works',
          title: 'UP主更多作品',
          items: playerState.upWorks,
        ),
    ];

    final ugcData = TvUgcPlayerData(
      bvid: currentVideo?.bvid ?? '',
      cid: currentVideo?.cid ?? 0,
      title: currentVideo?.title ?? '',
      author: currentVideo?.owner?.name ?? '',
      description: currentVideo?.rcmdReason ?? '',
      onlineCount: playerState.onlineCount,
      isPlaying: playerState.isPlaying,
      isLoading: playerState.isLoading,
      isBuffering: playerState.isBuffering,
      position: playerState.position,
      duration: playerState.duration,
      speed: playerState.speed,
      currentQn: playerState.currentQn,
      qualities: playerState.qualities,
      ugcSeason: playerState.ugcSeason,
      playMode: switch (playerState.playMode) {
        TvPlayMode.sequence => TvUgcPlayMode.sequential,
        TvPlayMode.loopSingle => TvUgcPlayMode.singleLoop,
        TvPlayMode.pauseAtEnd => TvUgcPlayMode.pauseAtEnd,
      },
      cardGroups: ugcCardGroups,
      error: playerState.error,
    );

    final ugcActions = TvUgcPlayerActions(
      onPlay: () {
        if (!playerState.isPlaying) notifier.togglePlay();
      },
      onPause: () {
        if (playerState.isPlaying) notifier.togglePlay();
      },
      onSeekTo: notifier.seekTo,
      onSeekBySeconds: (delta) {
        if (delta >= 0) {
          notifier.seekForward(seconds: delta);
        } else {
          notifier.seekBackward(seconds: -delta);
        }
      },
      onSelectQuality: notifier.changeQuality,
      onSelectSpeed: notifier.changeSpeed,
      onSelectPlayMode: (mode) {
        notifier.setPlayMode(
          switch (mode) {
            TvUgcPlayMode.sequential => TvPlayMode.sequence,
            TvUgcPlayMode.singleLoop => TvPlayMode.loopSingle,
            TvUgcPlayMode.pauseAtEnd => TvPlayMode.pauseAtEnd,
          },
        );
      },
      onSelectPart: notifier.changePart,
      onSelectCollectionVideo: (video) {
        notifier.playCollectionEpisode(video);
      },
      onSelectVideo: (video) async {
        if (video.bvid.isEmpty) return;
        notifier.pauseAndStopAudio();
        await TvMediaDispatcher.openUgc(
          context,
          video.bvid,
          coverUrl: video.pic,
        );
        // 等待独立播放页 dispose 微任务完成旧 owner 解绑，再恢复原视频流的精确进度
        await Future<void>.delayed(Duration.zero);
        if (mounted) {
          await notifier.resumePlayback();
        }
      },
    );

    // 监听进入纯享状态自动聚焦全屏播放器按键节点
    ref.listen(
      widget.playerProvider.select((s) => (s.isPurePlayback, s.showControls)),
      (prev, next) {
        final (prevPure, prevControls) = prev ?? (false, false);
        final (nextPure, nextControls) = next;
        if (nextPure && !nextControls && (!prevPure || prevControls)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _playerFocusNode.canRequestFocus) {
              _playerFocusNode.requestFocus();
            }
          });
        }
      },
    );

    if (isFeedLoading && videos.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: TvLoadingView(message: widget.loadingMessage),
      );
    }

    if (feedError != null && videos.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: TvErrorView(
          error: feedError,
          onRetry: widget.readRefresh(ref),
        ),
      );
    }

    final isRailVisible = !isPurePlayback && !showControls;
    final hudVideo = currentVideo ??
        (videos.isNotEmpty && currentIndex >= 0 && currentIndex < videos.length
            ? videos[currentIndex]
            : null);

    return TvKeyScope(
      onKeyEvent: _handleKeyEvent,
      child: TvBackHandler(
        enabled: isPurePlayback && !showControls,
        onBack: notifier.exitPurePlayback,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Stack(
            fit: StackFit.expand,
            children: [
              // 1. 统一 UGC 整页播放器控制层
              if (isPurePlayback || showControls)
                Positioned.fill(
                  key: ValueKey(widget.pureFocusKey),
                  child: TvUgcPlayer(
                    key: ValueKey(widget.ugcPlayerKey),
                    data: ugcData,
                    actions: ugcActions,
                    renderVideoViewport: false,
                    active: isPurePlayback || showControls,
                    canvasFocusNode: _playerFocusNode,
                    initialShowControls: showControls,
                    onOverlayVisibilityChanged: (visible) {
                      final currentShowControls =
                          ref.read(widget.playerProvider).showControls;
                      if (visible && !currentShowControls) {
                        notifier.openControls();
                      } else if (!visible && currentShowControls) {
                        notifier.closeControls();
                      }
                    },
                    onCanvasDirection: (direction) {
                      if (direction == TraversalDirection.up) {
                        notifier.playPrevious();
                        _triggerChannelHUD();
                        return true;
                      }
                      if (direction == TraversalDirection.down) {
                        notifier.playNext();
                        _triggerChannelHUD();
                        return true;
                      }
                      return false;
                    },
                  ),
                ),

              // 2. 上下键切台微型 HUD 指示
              if (hudVideo != null)
                Positioned(
                  key: ValueKey(widget.channelHudKey),
                  left: tokens.pageInset + widget.channelHudLeftOffset,
                  bottom: 48,
                  child: TvPassiveOverlay(
                    visible: _showChannelHUD,
                    duration: tokens.motionMedium,
                    child: widget.channelHudBuilder(
                      context,
                      hudVideo,
                      currentIndex,
                      playerState.isPlaying,
                    ),
                  ),
                ),

              // 3. 左侧悬浮视频列表导轨
              Positioned(
                key: ValueKey(widget.railKey),
                left: 0,
                top: 0,
                bottom: 0,
                child: AnimatedSlide(
                  offset: isRailVisible ? Offset.zero : const Offset(-1.2, 0),
                  duration: resolveTvMotion(context, tokens.motionSlow),
                  curve: tokens.enterCurve,
                  child: AnimatedOpacity(
                    opacity: isRailVisible ? 1.0 : 0.0,
                    duration: resolveTvMotion(context, tokens.motionMedium),
                    child: ExcludeFocus(
                      excluding: !isRailVisible,
                      child: widget.rail,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
