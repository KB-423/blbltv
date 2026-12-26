import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../models/video/video_item_model.dart';
import '../../../../widgets/tv_status_view.dart';
import '../providers/home_provider.dart';
import '../providers/home_state.dart';
import '../providers/recommend_player_provider.dart';
import '../providers/recommend_player_state.dart';
import '../widgets/tv_recommend_rail.dart';
import '../../../player/presentation/tv_media_dispatcher.dart';
import '../../../player/presentation/ugc/tv_ugc_player.dart';
import '../../../player/presentation/ugc/tv_ugc_player_contract.dart';

/// TV 沉浸式全屏推荐页
/// 核心架构与交互：
/// 1. 底层：全屏背景硬件加速视频播放器（默认起播首个视频）
/// 2. 左侧：悬浮推荐视频流导轨 (`TvRecommendRail`)，向下浏览时精简顶栏
/// 3. 沉浸：3秒静止或OK触发全屏纯享播放，隐藏列表与顶栏
/// 4. 切台：纯享播放状态按上下键直接切换上一个/下一个视频（保持纯享不唤出列表）
/// 5. 控制：按确定键 (OK) 呼出全功能控制面板 (`TvRecommendControlOverlay`)，首焦锁定在进度条，支持长按一键三连与合集浏览
/// 6. 多级返回：控制面板 -> 退出纯享恢复列表 -> 切回顶部导航栏（保留下部卡片焦点记忆）
class TvHomeScreen extends ConsumerStatefulWidget {
  const TvHomeScreen({super.key});

  @override
  ConsumerState<TvHomeScreen> createState() => _TvHomeScreenState();
}

class _TvHomeScreenState extends ConsumerState<TvHomeScreen> {
  final FocusNode _playerFocusNode = FocusNode(debugLabel: 'HomeScreenPlayerFocus');

  bool _showChannelHUD = false;
  Timer? _channelHudTimer;
  RecommendPlayerNotifier? _playerNotifier;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(recommendPlayerProvider.notifier).resumePlayback();
      }
    });
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return false;
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.contextMenu ||
            event.logicalKey == LogicalKeyboardKey.keyF)) {
      final playerState = ref.read(recommendPlayerProvider);
      // 仅在导轨浏览态由首页壳拉起控制层；纯享态与控制浮层态统一交由 TvUgcPlayer 单点接管，消除双监听冲突
      if (!playerState.isPurePlayback && !playerState.showControls) {
        ref.read(recommendPlayerProvider.notifier).openControls();
        return true;
      }
      return false;
    }
    return false;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _playerNotifier = ref.read(recommendPlayerProvider.notifier);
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
              debugPrint('[TvHomeScreen] 停止播放器失败: $error');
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
    _channelHudTimer = Timer(const Duration(milliseconds: 1800), () {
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
    final feedState = ref.watch(homeFeedProvider);
    final playerState = ref.watch(recommendPlayerProvider);
    final isPurePlayback = playerState.isPurePlayback;
    final showControls = playerState.showControls;
    final currentVideo = playerState.currentVideo;
    final currentIndex = ref.watch(recommendCurrentIndexProvider);
    final notifier = ref.read(recommendPlayerProvider.notifier);

    // 稿件伴随业务（合集、相关推荐、UP作品、点赞/投币/收藏/三连）统一交由 TvUgcPlayer 内置的
    // ugcVideoCompanionProvider 单源驱动；仅当外部状态显式注入（如测试桩）时透传。
    final ugcCardGroups = <TvUgcCardGroup>[
      if (playerState.relatedVideos.isNotEmpty)
        TvUgcCardGroup(id: 'related', title: '相关推荐', items: playerState.relatedVideos),
      if (playerState.upWorks.isNotEmpty)
        TvUgcCardGroup(id: 'up_works', title: 'UP主更多作品', items: playerState.upWorks),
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
      onSelectCollectionVideo: (video) {
        notifier.playCollectionEpisode(video);
      },
      onSelectVideo: (video) async {
        if (video.bvid.isEmpty) return;
        // 离开推荐视频流，暂存原推荐流进度与 index，进入独立稿件页（单稿件/合集模式）
        notifier.pauseAndStopAudio();
        await TvMediaDispatcher.openUgc(context, video.bvid);
        // 返回时恢复原推荐视频流的精确 index 与播放进度
        if (mounted) {
          notifier.resumePlayback();
        }
      },
    );

    // 监听进入纯享状态自动聚焦全屏播放器按键节点
    ref.listen(recommendPlayerProvider.select((s) => (s.isPurePlayback, s.showControls)), (
      prev,
      next,
    ) {
      final (prevPure, prevControls) = prev ?? (false, false);
      final (nextPure, nextControls) = next;

      // 进入纯享且无控制层时，立即自愈聚焦全屏播放器按键节点
      if (nextPure && !nextControls) {
        if (!prevPure || prevControls) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _playerFocusNode.canRequestFocus) {
              _playerFocusNode.requestFocus();
            }
          });
        }
      }
    });

    if (feedState.isLoading && feedState.videos.isEmpty) {
      return const Scaffold(
        backgroundColor: Colors.transparent,
        body: TvLoadingView(message: '正在为您推荐精彩内容...'),
      );
    }

    if (feedState.error != null && feedState.videos.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: TvErrorView(
          error: feedState.error!,
          onRetry: () => ref.read(homeFeedProvider.notifier).refresh(),
        ),
      );
    }

    final isRailVisible = !isPurePlayback && !showControls;

    return TvBackHandler(
      enabled: isPurePlayback && !showControls,
      onBack: notifier.exitPurePlayback,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // 1. 统一 UGC 整页播放器控制层（纯享态激活，内置 OK 状态机 + 底部卡片组 + 右侧透明栈）
            if (isPurePlayback || showControls)
              Positioned.fill(
                key: const ValueKey('home_pure_focus'),
                child: TvUgcPlayer(
                  key: const ValueKey('home_ugc_player'),
                  data: ugcData,
                  actions: ugcActions,
                  renderVideoViewport: false,
                  active: isPurePlayback || showControls,
                  canvasFocusNode: _playerFocusNode,
                  initialShowControls: showControls,
                  onOverlayVisibilityChanged: (visible) {
                    final currentShowControls =
                        ref.read(recommendPlayerProvider).showControls;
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
            _buildChannelHUD(currentVideo, currentIndex, feedState),

            // 3. 左侧悬浮推荐列表导轨 (平滑淡入滑出 + 焦点隔离)
            Positioned(
              key: const ValueKey('home_recommend_rail'),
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
                  child: ExcludeFocus(excluding: !isRailVisible, child: const TvRecommendRail()),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChannelHUD(VideoItemModel? currentVideo, int currentIndex, HomeFeedState feedState) {
    final tokens = TvDesignSystem.of(context);
    final current =
        currentVideo ??
        (feedState.videos.isNotEmpty && currentIndex >= 0 && currentIndex < feedState.videos.length
            ? feedState.videos[currentIndex]
            : null);

    if (current == null) return const SizedBox.shrink();

    return Positioned(
      key: const ValueKey('home_channel_hud'),
      left: tokens.pageInset,
      bottom: 48,
      child: IgnorePointer(
        child: AnimatedOpacity(
          opacity: _showChannelHUD ? 1.0 : 0.0,
          duration: resolveTvMotion(context, tokens.motionMedium),
          child: AnimatedContainer(
            duration: resolveTvMotion(context, tokens.motionFast),
            padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 18, 10),
            decoration: BoxDecoration(
              color: tokens.surfaceRaised.withValues(alpha: 0.90),
              borderRadius: tokens.panelRadius,
              border: Border.all(color: tokens.hairline),
              boxShadow: [
                BoxShadow(
                  color: tokens.shadow.withValues(alpha: 0.64),
                  blurRadius: 30,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    borderRadius: tokens.cardRadius,
                    color: tokens.accent.withValues(alpha: 0.14),
                  ),
                  child: Icon(Icons.play_arrow_rounded, color: tokens.accent, size: 18),
                ),
                const SizedBox(width: 11),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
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
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'CHANNEL ${currentIndex + 1}',
                        style: TextStyle(
                          color: tokens.accentCool,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Icon(Icons.keyboard_double_arrow_up_rounded, color: tokens.textMuted, size: 16),
                Icon(Icons.keyboard_double_arrow_down_rounded, color: tokens.textMuted, size: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
