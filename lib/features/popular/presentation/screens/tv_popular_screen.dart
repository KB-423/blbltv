import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/tv_design_system.dart';

import '../../../../core/tv_focus/tv_focus.dart';
import '../../../player/presentation/tv_media_dispatcher.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../models/video/video_item_model.dart';
import '../../../../widgets/tv_status_view.dart';
import '../../../home/presentation/providers/recommend_player_state.dart';
import '../../../player/presentation/ugc/tv_ugc_player.dart';
import '../../../player/presentation/ugc/tv_ugc_player_contract.dart';
import '../providers/popular_player_provider.dart';
import '../providers/popular_provider.dart';
import '../widgets/tv_popular_rail.dart';

/// TV 全站热门专区全屏视频流屏幕 (与推荐视频流体验统一，零Mock)
/// 核心架构与交互：
/// 1. 底层：全屏硬件加速视频流（由 TvMainShell 统一承载 GlobalTvVideoSurface，默认起播首个视频）
/// 2. 左侧：悬浮热门视频流导轨 (TvPopularRail)，含 TOP 1~3 勋章标识
/// 3. 沉浸：5秒静止或 OK 触发全屏纯享播放，隐藏列表与顶栏
/// 4. 切台：纯享模式下按上下键即时换流切台（保持纯享，零遮挡，仅弹出微型 HUD）
/// 5. 状态：切页离开时通过 pauseAndStopAudio() 冻结快照，切回时 0ms 恢复
class TvPopularScreen extends ConsumerStatefulWidget {
  const TvPopularScreen({super.key});

  @override
  ConsumerState<TvPopularScreen> createState() => _TvPopularScreenState();
}

class _TvPopularScreenState extends ConsumerState<TvPopularScreen> {
  final FocusNode _playerFocusNode = FocusNode(debugLabel: 'PopularScreenPlayerFocus');

  bool _showChannelHUD = false;
  Timer? _channelHudTimer;
  PopularPlayerNotifier? _playerNotifier;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(popularPlayerProvider.notifier).resumePlayback();
      }
    });
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return false;
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.contextMenu ||
            event.logicalKey == LogicalKeyboardKey.keyF)) {
      final playerState = ref.read(popularPlayerProvider);
      // 仅在导轨浏览态由外层壳拉起控制层；纯享态与控制浮层态统一交由 TvUgcPlayer 单点接管
      if (!playerState.isPurePlayback && !playerState.showControls) {
        ref.read(popularPlayerProvider.notifier).openControls();
        return true;
      }
      return false;
    }
    return false;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _playerNotifier = ref.read(popularPlayerProvider.notifier);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    _channelHudTimer?.cancel();
    _playerFocusNode.dispose();
    // 离开页面时延后一拍停止播放，避免在组件卸载阶段修改 Riverpod 状态。
    final notifier = _playerNotifier;
    if (notifier != null) {
      unawaited(
        Future<void>.microtask(notifier.pauseAndStopAudio)
            .catchError((Object error, StackTrace stack) {
              debugPrint('[TvPopularScreen] 停止播放器失败: $error');
            }),
      );
    }
    super.dispose();
  }

  void _triggerChannelHUD() {
    _channelHudTimer?.cancel();
    setState(() {
      _showChannelHUD = true;
    });
    _channelHudTimer = Timer(const Duration(milliseconds: 2200), () {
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
    final feedState = ref.watch(popularFeedProvider);
    final playerState = ref.watch(popularPlayerProvider);
    final isPurePlayback = playerState.isPurePlayback;
    final showControls = playerState.showControls;
    final currentVideo = playerState.currentVideo;
    final currentIndex = ref.watch(popularCurrentIndexProvider);
    final isPlaying = playerState.isPlaying;
    final notifier = ref.read(popularPlayerProvider.notifier);

    // 焦点自愈机制：进入纯享且无控制浮层时聚焦全屏播放器按键节点
    ref.listen(popularPlayerProvider.select((s) => (s.isPurePlayback, s.showControls)), (
      prev,
      next,
    ) {
      final (prevPure, prevControls) = prev ?? (false, false);
      final (nextPure, nextControls) = next;
      if (nextPure && !nextControls && (!prevPure || prevControls)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _playerFocusNode.canRequestFocus) {
            _playerFocusNode.requestFocus();
          }
        });
      }
    });

    if (feedState.isLoading && feedState.videos.isEmpty) {
      return const Scaffold(
        backgroundColor: Colors.transparent,
        body: TvLoadingView(message: '正在拉取全站热门榜单...'),
      );
    }

    if (feedState.error != null && feedState.videos.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: TvErrorView(
          error: feedState.error!,
          onRetry: () => ref.read(popularFeedProvider.notifier).refresh(),
        ),
      );
    }

    final isRailVisible = !isPurePlayback && !showControls;

    final popularUgcData = TvUgcPlayerData(
      bvid: currentVideo?.bvid ?? '',
      cid: currentVideo?.cid ?? 0,
      title: currentVideo?.title ?? '',
      author: currentVideo?.owner?.name ?? '',
      description: currentVideo?.rcmdReason ?? '',
      onlineCount: playerState.onlineCount,
      isPlaying: isPlaying,
      isLoading: playerState.isLoading,
      isBuffering: playerState.isBuffering,
      position: playerState.position,
      duration: playerState.duration,
      speed: playerState.speed,
      currentQn: playerState.currentQn,
      qualities: playerState.qualities,
      playMode: switch (playerState.playMode) {
        TvPlayMode.sequence => TvUgcPlayMode.sequential,
        TvPlayMode.loopSingle => TvUgcPlayMode.singleLoop,
        TvPlayMode.pauseAtEnd => TvUgcPlayMode.pauseAtEnd,
      },
      // 底部卡片组由 TvUgcPlayer 按 bvid 自驱动拉取（相关推荐 + UP主更多作品），全站稿件 100% 一致
      error: playerState.error,
    );

    final popularUgcActions = TvUgcPlayerActions(
      onPlay: () {
        if (!isPlaying) notifier.togglePlay();
      },
      onPause: () {
        if (isPlaying) notifier.togglePlay();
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
      onSelectCollectionVideo: (video) {
        notifier.playCollectionEpisode(video);
      },
      onSelectVideo: (video) async {
        if (video.bvid.isEmpty) return;
        // 离开热门视频流，暂存原热门流进度与 index，进入独立稿件页（单稿件/合集模式）
        notifier.pauseAndStopAudio();
        await TvMediaDispatcher.openUgc(context, video.bvid);
        // 返回时恢复原热门视频流的精确 index 与播放进度
        if (mounted) {
          notifier.resumePlayback();
        }
      },
    );

    return TvBackHandler(
      enabled: isPurePlayback && !showControls,
      onBack: notifier.exitPurePlayback,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // 1. 统一 UGC 整页播放器控制层（与推荐页完全一致，支持菜单/OK 呼出悬浮控制）
            if (isPurePlayback || showControls)
              Positioned.fill(
                key: const ValueKey('popular_pure_focus'),
                child: TvUgcPlayer(
                  key: const ValueKey('popular_ugc_player'),
                  data: popularUgcData,
                  actions: popularUgcActions,
                  renderVideoViewport: false,
                  active: isPurePlayback || showControls,
                  canvasFocusNode: _playerFocusNode,
                  initialShowControls: showControls,
                  onOverlayVisibilityChanged: (visible) {
                    final currentShowControls =
                        ref.read(popularPlayerProvider).showControls;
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
            _buildChannelHUD(currentVideo, currentIndex, isPlaying, feedState),

            // 3. 左侧悬浮热门列表导轨 (平滑淡入滑出 + 焦点隔离)
            Positioned(
              key: const ValueKey('popular_rail'),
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
                  child: ExcludeFocus(excluding: !isRailVisible, child: const TvPopularRail()),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChannelHUD(
    VideoItemModel? currentVideo,
    int currentIndex,
    bool isPlaying,
    PopularState feedState,
  ) {
    final tokens = TvDesignSystem.of(context);
    final current =
        currentVideo ??
        (feedState.videos.isNotEmpty && currentIndex >= 0 && currentIndex < feedState.videos.length
            ? feedState.videos[currentIndex]
            : null);

    if (current == null) return const SizedBox.shrink();

    final rank = currentIndex >= 0 ? currentIndex + 1 : 1;

    return Positioned(
      key: const ValueKey('popular_channel_hud'),
      left: tokens.pageInset - 8,
      bottom: 48,
      child: IgnorePointer(
        child: AnimatedOpacity(
          opacity: _showChannelHUD ? 1.0 : 0.0,
          duration: resolveTvMotion(context, tokens.motionMedium),
          child: AnimatedContainer(
            duration: resolveTvMotion(context, tokens.motionFast),
            padding: const EdgeInsetsDirectional.fromSTEB(14, 11, 18, 11),
            decoration: BoxDecoration(
              color: tokens.surfaceRaised.withValues(alpha: 0.94),
              borderRadius: tokens.panelRadius,
              border: Border.all(color: tokens.hairline),
              boxShadow: [
                BoxShadow(
                  color: tokens.shadow.withValues(alpha: 0.68),
                  blurRadius: 32,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 榜单名次
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: rank <= 3 ? tokens.accent.withValues(alpha: 0.18) : tokens.glass,
                    borderRadius: tokens.cardRadius,
                  ),
                  child: Text(
                    'TOP $rank',
                    style: TextStyle(
                      color: rank <= 3 ? tokens.accent : tokens.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // 播放状态图标
                Icon(
                  isPlaying ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  size: 20,
                  color: tokens.textSecondary,
                ),
                const SizedBox(width: 8),
                // 视频标题与 UP 主
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        current.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${(current.owner?.name.isNotEmpty == true ? current.owner!.name : "UP主")} · ${Formatters.formatCount(current.stat?.view)}播放',
                        style: TextStyle(color: tokens.textSecondary, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
