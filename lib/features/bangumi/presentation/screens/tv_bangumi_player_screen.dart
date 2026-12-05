import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/player/global_player_manager.dart';
import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../router/route_paths.dart';
import '../../../../widgets/tv_status_view.dart';
import '../../../../widgets/tv_video_viewport.dart';
import '../../../player/presentation/providers/player_provider.dart';
import '../../../player/presentation/widgets/tv_episode_drawer.dart';
import '../../../player/presentation/widgets/tv_player_controls.dart';
import '../../../player/presentation/widgets/tv_player_debug_overlay.dart';
import '../../../player/presentation/widgets/tv_quality_panel.dart';
import '../../../player/presentation/widgets/tv_seek_hud.dart';
import '../providers/bangumi_player_provider.dart';
import '../providers/bangumi_player_state.dart';

/// TV 全屏番剧/影视播放器界面
/// 具备：
/// - 严密的大屏 D-Pad 焦点控制模型
/// - 多集/选集抽屉平滑切集
/// - 多级返回拦截 (Drawer -> Panel -> Controls -> Exit)
/// - 退出第 0 毫秒强制掐断音频与释放硬解资源
class TvBangumiPlayerScreen extends ConsumerStatefulWidget {
  final int seasonId;
  final int? epId;

  const TvBangumiPlayerScreen({super.key, required this.seasonId, this.epId});

  @override
  ConsumerState<TvBangumiPlayerScreen> createState() =>
      _TvBangumiPlayerScreenState();
}

class _TvBangumiPlayerScreenState extends ConsumerState<TvBangumiPlayerScreen>
    with WidgetsBindingObserver {
  final FocusNode _videoFocusNode = FocusNode(debugLabel: 'BangumiVideoFocus');
  final FocusNode _playPauseFocusNode = FocusNode(
    debugLabel: 'BangumiPlayPauseBtn',
  );
  final FocusNode _qualityFocusNode = FocusNode(
    debugLabel: 'BangumiQualityBtn',
  );
  final FocusNode _episodeBtnFocusNode = FocusNode(
    debugLabel: 'BangumiEpisodeBtn',
  );

  // 长按快进/快退状态机
  bool _isSeekingLongPress = false;
  Duration _currentSeekTarget = Duration.zero;
  bool _isSeekForward = true;
  Timer? _longPressSeekTimer;
  DateTime? _seekStartTime;
  int _accumulatedSeekSeconds = 0;

  bool _isExiting = false;
  BangumiPlayerNotifier? _playerNotifier;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _videoFocusNode.requestFocus();
      }
    });
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return false;
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.contextMenu ||
            event.logicalKey == LogicalKeyboardKey.keyF)) {
      ref
          .read(bangumiPlayerProvider(widget.seasonId).notifier)
          .toggleControls();
      return true;
    }
    return false;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    WidgetsBinding.instance.removeObserver(this);
    _longPressSeekTimer?.cancel();
    _videoFocusNode.dispose();
    _playPauseFocusNode.dispose();
    _qualityFocusNode.dispose();
    _episodeBtnFocusNode.dispose();

    // 关键生命周期保障：组件卸载时立即停止音频与释放硬解实例，杜绝后台残留播放
    _playerNotifier?.disposePlayer();
    _playerNotifier = null;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      _playerNotifier?.pause();
    } else if (state == AppLifecycleState.resumed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _videoFocusNode.requestFocus();
        }
      });
    }
  }

  void _safeNavigateBack(BuildContext context, String fallbackPath) {
    if (!context.mounted) return;
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    try {
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        if (router.canPop()) {
          router.pop();
        } else {
          router.go(fallbackPath);
        }
      }
    } catch (_) {}
  }

  void _startLongPressSeek(
    bool isForward,
    BangumiPlayerState playerState,
    BangumiPlayerNotifier notifier,
  ) {
    _longPressSeekTimer?.cancel();
    _isSeekForward = isForward;
    _seekStartTime = DateTime.now();
    _currentSeekTarget = notifier.currentPosition;
    _accumulatedSeekSeconds = isForward ? 10 : -10;
    _isSeekingLongPress = false;

    _longPressSeekTimer = Timer(const Duration(milliseconds: 280), () {
      if (!mounted) return;
      setState(() {
        _isSeekingLongPress = true;
      });

      _longPressSeekTimer = Timer.periodic(const Duration(milliseconds: 150), (
        timer,
      ) {
        if (!mounted) {
          timer.cancel();
          return;
        }

        final elapsed = DateTime.now()
            .difference(_seekStartTime!)
            .inMilliseconds;
        final int step = elapsed > 2500 ? 30 : (elapsed > 1200 ? 20 : 10);
        final int delta = _isSeekForward ? step : -step;
        _accumulatedSeekSeconds += delta;

        final newTarget = _currentSeekTarget + Duration(seconds: delta);
        final maxDur = playerState.duration;
        _currentSeekTarget = newTarget < Duration.zero
            ? Duration.zero
            : (maxDur > Duration.zero && newTarget > maxDur
                  ? maxDur
                  : newTarget);

        setState(() {});
      });
    });
  }

  void _finishLongPressSeek(BangumiPlayerNotifier notifier) {
    final wasLongPress = _isSeekingLongPress;
    _longPressSeekTimer?.cancel();
    _longPressSeekTimer = null;

    if (wasLongPress) {
      notifier.seekTo(_currentSeekTarget);
      setState(() {
        _isSeekingLongPress = false;
        _accumulatedSeekSeconds = 0;
      });
    } else {
      if (_isSeekForward) {
        notifier.seekForward(seconds: 10);
      } else {
        notifier.seekBackward(seconds: 10);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final playerState = ref.watch(bangumiPlayerProvider(widget.seasonId));
    final notifier = ref.read(bangumiPlayerProvider(widget.seasonId).notifier);
    _playerNotifier = notifier;

    final showDebugOverlay = ref.watch(playerDebugOverlayProvider);
    final isKernelBound = ref.watch(
      globalPlayerManagerProvider.select(
        (s) => s.activeOwnerId == 'bangumi:${widget.seasonId}',
      ),
    );
    final hasKernelVideo =
        isKernelBound &&
        ref.read(globalPlayerManagerProvider.notifier).hasVideoEngine;

    final curEp =
        playerState.episodes.isNotEmpty &&
            playerState.currentEpIndex < playerState.episodes.length
        ? playerState.episodes[playerState.currentEpIndex]
        : null;

    final episodeSubtitle = curEp != null
        ? '${curEp.title} ${curEp.longTitle}'.trim()
        : '';

    // 焦点自愈 1：控制栏隐藏时交接回视频画面；呼出时聚焦核心控制按钮
    ref.listen(
      bangumiPlayerProvider(widget.seasonId).select((s) => s.showControls),
      (prev, show) {
        if (prev == true && !show) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _videoFocusNode.requestFocus();
          });
        } else if (prev == false && show) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            final s = ref.read(bangumiPlayerProvider(widget.seasonId));
            if (!s.showQualityPanel &&
                !s.showEpisodeDrawer &&
                _playPauseFocusNode.canRequestFocus) {
              _playPauseFocusNode.requestFocus();
            }
          });
        }
      },
    );

    // 焦点自愈 2：画质面板关闭时交接回按钮
    ref.listen(
      bangumiPlayerProvider(widget.seasonId).select((s) => s.showQualityPanel),
      (prev, show) {
        if (prev == true && !show) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              if (ref
                  .read(bangumiPlayerProvider(widget.seasonId))
                  .showControls) {
                _qualityFocusNode.requestFocus();
              } else {
                _videoFocusNode.requestFocus();
              }
            }
          });
        }
      },
    );

    // 焦点自愈 3：选集抽屉关闭时交接回按钮
    ref.listen(
      bangumiPlayerProvider(widget.seasonId).select((s) => s.showEpisodeDrawer),
      (prev, show) {
        if (prev == true && !show) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              if (ref
                  .read(bangumiPlayerProvider(widget.seasonId))
                  .showControls) {
                _episodeBtnFocusNode.requestFocus();
              } else {
                _videoFocusNode.requestFocus();
              }
            }
          });
        }
      },
    );

    final episodesList = playerState.episodes.asMap().entries.map((e) {
      final ep = e.value;
      return TvEpisodeItem(
        index: e.key,
        title: ep.title,
        subtitle: ep.longTitle.isNotEmpty ? ep.longTitle : ep.title,
        badge: ep.badge.isNotEmpty ? ep.badge : null,
        durationSeconds: ep.duration,
        bvid: ep.bvid,
        cid: ep.cid,
      );
    }).toList();

    final isHdrSurfaceActive = ref.watch(
      globalPlayerManagerProvider.select((s) => s.isHdrSurfaceActive),
    );

    return TvBackRoot(
      onNativePop: () {
        if (!_isExiting) {
          _isExiting = true;
          notifier.pauseAndStopAudio();
        }
      },
      child: TvBackHandler(
        enabled:
            playerState.showEpisodeDrawer ||
            playerState.showQualityPanel ||
            playerState.showControls,
        onBack: () {
          if (playerState.showEpisodeDrawer) {
            notifier.closeEpisodeDrawer();
          } else if (playerState.showQualityPanel) {
            notifier.closeQualityPanel();
          } else {
            notifier.hideControls();
          }
        },
        // 原生 Media3 SurfaceView 在 FlutterView 下层，宿主必须保持透明。
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Stack(
            fit: StackFit.expand,
            children: [
              // 1. 视频渲染主体与焦点监听
              TvFocusable(
                id: TvFocusId.playerCanvas,
                focusNode: _videoFocusNode,
                autofocus: true,
                enableEffects: false,
                onSelect: () {
                  notifier.togglePlay();
                  notifier.showControlsTemporarily();
                },
                onDirection: (direction) {
                  if (direction == TraversalDirection.down) {
                    notifier.showControlsTemporarily();
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) {
                        _playPauseFocusNode.requestFocus();
                      }
                    });
                    return true;
                  } else if (direction == TraversalDirection.left) {
                    _startLongPressSeek(false, playerState, notifier);
                    _finishLongPressSeek(notifier);
                    return true;
                  } else if (direction == TraversalDirection.right) {
                    _startLongPressSeek(true, playerState, notifier);
                    _finishLongPressSeek(notifier);
                    return true;
                  } else if (direction == TraversalDirection.up) {
                    notifier.showControlsTemporarily();
                    return true;
                  }
                  return false;
                },
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    notifier.toggleControls();
                    _videoFocusNode.requestFocus();
                  },
                  child: Center(
                    child: (hasKernelVideo || isHdrSurfaceActive)
                        ? const TvVideoViewport(fit: BoxFit.contain)
                        : const SizedBox.shrink(),
                  ),
                ),
              ),

              // 2. 缓冲动画
              if (playerState.isLoading || playerState.isBuffering)
                Center(
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: CircularProgressIndicator(
                      strokeWidth: 3.0,
                      valueColor: AlwaysStoppedAnimation<Color>(tokens.accent),
                    ),
                  ),
                ),

              // 3. 极客调试面板
              if (showDebugOverlay)
                Positioned(
                  top: 20,
                  left: 20,
                  child: TvPlayerDebugOverlay(
                    title: '${playerState.seasonTitle} $episodeSubtitle',
                    qn: playerState.currentQn,
                    cdnUrl: playerState.currentPlayUrl,
                  ),
                ),

              // 4. 长按快进快退 HUD
              if (_isSeekingLongPress)
                TvSeekHUD(
                  isForward: _isSeekForward,
                  targetPosition: _currentSeekTarget,
                  duration: playerState.duration,
                  accumulatedSeconds: _accumulatedSeekSeconds,
                ),

              // 5. 错误提示
              if (playerState.error != null && !playerState.isLoading)
                Center(
                  child: TvErrorView(
                    error: playerState.error!,
                    onRetry: () => notifier.retry(),
                  ),
                ),

              // 6. 播放器控制栏浮层
              TvAnimatedOverlaySwitcher(
                visible: playerState.showControls,
                debugKey: 'bangumi.player.controls',
                duration: tokens.motionMedium,
                slideOffset: const Offset(0, 0.035),
                child: TvPlayerControls(
                  title: playerState.seasonTitle.isNotEmpty
                      ? playerState.seasonTitle
                      : '加载中...',
                  subtitle: episodeSubtitle,
                  badgeText: '番剧',
                  badgeColor: tokens.accent,
                  isPlaying: playerState.isPlaying,
                  position: playerState.position,
                  duration: playerState.duration,
                  currentQn: playerState.currentQn,
                  qualities: playerState.qualities,
                  showDebugOverlay: showDebugOverlay,
                  hasEpisodes: playerState.episodes.length > 1,
                  episodeButtonLabel:
                      '选集 (${curEp?.title ?? "${playerState.currentEpIndex + 1}"})',
                  playPauseFocusNode: _playPauseFocusNode,
                  qualityFocusNode: _qualityFocusNode,
                  episodeBtnFocusNode: _episodeBtnFocusNode,
                  onFocusVideo: () => _videoFocusNode.requestFocus(),
                  onUserInteraction: notifier.showControlsTemporarily,
                  onToggleDebugOverlay: () =>
                      ref.read(playerDebugOverlayProvider.notifier).toggle(),
                  onTogglePlay: notifier.togglePlay,
                  onSeekBackward: () => notifier.seekBackward(seconds: 10),
                  onSeekForward: () => notifier.seekForward(seconds: 10),
                  onLongSeekBackward: () => notifier.seekBackward(seconds: 30),
                  onLongSeekForward: () => notifier.seekForward(seconds: 30),
                  onOpenQuality: notifier.openQualityPanel,
                  onOpenEpisodes: notifier.openEpisodeDrawer,
                  onBack: () {
                    notifier.pauseAndStopAudio();
                    _safeNavigateBack(context, RoutePaths.bangumi);
                  },
                ),
              ),

              // 7. 画质选择面板
              TvAnimatedOverlaySwitcher(
                visible: playerState.showQualityPanel,
                debugKey: 'bangumi.player.quality',
                duration: tokens.motionMedium,
                slideOffset: const Offset(0.035, 0),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    GestureDetector(
                      onTap: notifier.closeQualityPanel,
                      child: const ColoredBox(color: Colors.black45),
                    ),
                    Positioned(
                      top: 0,
                      right: 0,
                      bottom: 0,
                      child: TvQualityPanel(
                        qualities: playerState.qualities,
                        currentQn: playerState.currentQn,
                        onSelectQuality: (qn) => notifier.changeQuality(qn),
                        onClose: notifier.closeQualityPanel,
                      ),
                    ),
                  ],
                ),
              ),

              // 8. 番剧选集抽屉
              TvAnimatedOverlaySwitcher(
                visible: playerState.showEpisodeDrawer,
                debugKey: 'bangumi.player.episodes',
                duration: tokens.motionMedium,
                slideOffset: const Offset(0.035, 0),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    GestureDetector(
                      onTap: notifier.closeEpisodeDrawer,
                      child: const ColoredBox(color: Colors.black45),
                    ),
                    Positioned(
                      top: 0,
                      right: 0,
                      bottom: 0,
                      child: TvEpisodeDrawer(
                        drawerTitle: '剧集列表',
                        countLabel: '共${playerState.episodes.length}集',
                        episodes: episodesList,
                        currentIndex: playerState.currentEpIndex,
                        onSelectEpisode: notifier.changeEpisode,
                        onClose: notifier.closeEpisodeDrawer,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
