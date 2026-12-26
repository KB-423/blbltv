import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/player/global_player_manager.dart';
import '../../../../core/player/player_overlay_state.dart';
import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../main/presentation/widgets/tv_top_bar.dart';
import '../../../player/presentation/pgc/tv_pgc_player.dart';
import '../../../player/presentation/ugc/tv_ugc_player_contract.dart';
import '../../../player/presentation/providers/player_provider.dart';
import '../../../player/presentation/widgets/tv_player_debug_overlay.dart';
import '../providers/bangumi_player_provider.dart';
import '../widgets/tv_bangumi_purchase_dialog.dart';

/// TV 全屏番剧/影视播放器界面
/// 统一托管给 [TvPgcPlayer]，按视频类型内聚控制层、焦点流与弹幕，
/// 并在退出第 0 毫秒强制掐断音频、落盘集数与进度并释放硬解资源。
class TvBangumiPlayerScreen extends ConsumerStatefulWidget {
  final int seasonId;
  final int? epId;

  const TvBangumiPlayerScreen({super.key, required this.seasonId, this.epId});

  @override
  ConsumerState<TvBangumiPlayerScreen> createState() => _TvBangumiPlayerScreenState();
}

class _TvBangumiPlayerScreenState extends ConsumerState<TvBangumiPlayerScreen>
    with WidgetsBindingObserver {
  final FocusNode _videoFocusNode = FocusNode(debugLabel: 'BangumiVideoFocus');

  bool _isExiting = false;
  BangumiPlayerNotifier? _playerNotifier;
  Route<void>? _activePurchaseRoute;
  TvUgcPlayMode _playMode = TvUgcPlayMode.sequential;
  int _currentCdnIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.epId != null) {
      ref
          .read(bangumiPlayerProvider(widget.seasonId).notifier)
          .setInitialEpisodeId(widget.epId);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _videoFocusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dismissPurchaseRoute();
    _videoFocusNode.dispose();

    // 关键生命周期保障：组件卸载时立即停止音频与释放硬解实例，杜绝后台残留播放
    _playerNotifier?.disposePlayer();
    _playerNotifier = null;
    super.dispose();
  }

  void _dismissPurchaseRoute() {
    final route = _activePurchaseRoute;
    if (route == null) return;
    _activePurchaseRoute = null;
    if (route.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route.isActive) {
          route.navigator?.removeRoute(route);
        }
      });
    }
  }

  void _syncPurchaseDialog(bool show, BangumiPlayerNotifier notifier) {
    if (show && _activePurchaseRoute == null) {
      late final TvModalOverlayRoute<void> route;
      route = TvBangumiPurchaseDialog.buildRoute(
        seasonId: widget.seasonId,
        onClose: () {
          notifier.closePurchaseDialog();
          if (route.isActive) {
            route.navigator?.pop();
          }
        },
        onRefresh: () async {
          await notifier.checkPurchaseAndResume();
        },
      );
      _activePurchaseRoute = route;
      Navigator.of(context).push<void>(route).whenComplete(() {
        if (identical(_activePurchaseRoute, route)) {
          _activePurchaseRoute = null;
        }
        if (!mounted) return;
        notifier.closePurchaseDialog();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _videoFocusNode.canRequestFocus) {
            _videoFocusNode.requestFocus();
          }
        });
      });
    } else if (!show && _activePurchaseRoute != null) {
      _dismissPurchaseRoute();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 后台暂停与前台自动续播由原生 TvMedia3PlayerManager 统一管理，此处仅落盘进度与心跳。
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _playerNotifier?.reportHistoryHeartbeat();
    } else if (state == AppLifecycleState.resumed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _videoFocusNode.requestFocus();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final playerState = ref.watch(bangumiPlayerProvider(widget.seasonId));
    final notifier = ref.read(bangumiPlayerProvider(widget.seasonId).notifier);
    _playerNotifier = notifier;

    ref.listen<bool>(
      bangumiPlayerProvider(widget.seasonId).select((s) => s.showPurchaseDialog),
      (prev, next) {
        if (prev == next) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _syncPurchaseDialog(next, notifier);
          }
        });
      },
    );

    if (playerState.showPurchaseDialog && _activePurchaseRoute == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ref.read(bangumiPlayerProvider(widget.seasonId)).showPurchaseDialog) {
          _syncPurchaseDialog(true, notifier);
        }
      });
    }

    final showDebugOverlay = ref.watch(playerDebugOverlayProvider);
    final playerOverlayVisible = ref.watch(
      playerOverlayProvider.select((s) => s.isControlsVisible),
    );
    final payInfo = playerState.payInfo;
    final previewHint = payInfo != null
        ? '试看前 6 分钟 · ${payInfo.priceSummary}'
        : '试看前 6 分钟 · 需购买正片';
    final isKernelBound = ref.watch(
      globalPlayerManagerProvider.select((s) => s.activeOwnerId == 'bangumi:${widget.seasonId}'),
    );
    final hasKernelVideo =
        isKernelBound && ref.read(globalPlayerManagerProvider.notifier).hasVideoEngine;

    final curEp =
        playerState.episodes.isNotEmpty && playerState.currentEpIndex < playerState.episodes.length
        ? playerState.episodes[playerState.currentEpIndex]
        : null;

    final episodeSubtitle = curEp != null ? '${curEp.title} ${curEp.longTitle}'.trim() : '';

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
      // 原生 Media3 SurfaceView 在 FlutterView 下层，宿主必须保持透明。
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // 1. 统一 PGC 整页播放器（番剧 / 电视剧 / 电影 / 纪录片 / 综艺）
            Positioned.fill(
              child: TvPgcPlayer(
                seasonId: widget.seasonId,
                seasonTitle: playerState.seasonTitle,
                episodes: playerState.episodes,
                currentEpIndex: playerState.currentEpIndex,
                isPlaying: playerState.isPlaying,
                isLoading: playerState.isLoading,
                isBuffering: playerState.isBuffering,
                position: playerState.position,
                duration: playerState.duration,
                speed: ref.watch(globalPlayerManagerProvider.select((s) => s.speed)),
                currentQn: playerState.currentQn,
                qualities: playerState.qualities,
                currentPlayUrl: playerState.currentPlayUrl,
                videoFallbackUrls: notifier.videoFallbackUrls,
                currentCdnIndex: _currentCdnIndex,
                playMode: _playMode,
                description: episodeSubtitle,
                error: playerState.error,
                renderVideoViewport: hasKernelVideo || isHdrSurfaceActive,
                canvasFocusNode: _videoFocusNode,
                initialShowControls: playerState.showControls,
                isPreview: playerState.isPreview,
                previewHint: previewHint,
                purchaseActionLabel: payInfo?.actionLabel ?? '扫码购买正片',
                onOpenPurchase: playerState.isPreview
                    ? () => notifier.openPurchaseDialog()
                    : null,
                onOverlayVisibilityChanged: (visible) {
                  final currentShowControls = ref
                      .read(bangumiPlayerProvider(widget.seasonId))
                      .showControls;
                  if (!visible && currentShowControls) {
                    notifier.hideControls();
                  }
                },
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
                onSelectEpisode: notifier.changeEpisode,
                onSelectQuality: notifier.changeQuality,
                onSelectSpeed: (s) {
                  ref
                      .read(globalPlayerManagerProvider.notifier)
                      .setRateFor('bangumi:${widget.seasonId}', s);
                },
                onSelectPlayMode: (mode) {
                  setState(() => _playMode = mode);
                  notifier.setPlayMode(mode);
                },
                onSelectCdnLine: (idx) {
                  setState(() => _currentCdnIndex = idx);
                  notifier.selectCdnLine(idx);
                },
                onRetry: notifier.retry,
              ),
            ),

            // 2. 右上角头像与时间（与播放器悬浮控制层同步显隐）
            const TvStandalonePlayerStatusOverlay(),

            // 3. 试看态静默提示条（控制浮层未展开、未弹窗时轻量展示）
            if (playerState.isPreview &&
                !playerState.isLoading &&
                !playerState.showPurchaseDialog &&
                !playerOverlayVisible)
              Positioned(
                left: 40,
                bottom: 36,
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.surfaceRaised.withValues(alpha: 0.78),
                      borderRadius: tokens.pillRadius,
                      border: Border.all(
                        color: tokens.warning.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.lock_clock_rounded,
                          size: 16,
                          color: tokens.warning,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '试看前 6 分钟 · 按菜单键扫码购买完整正片',
                          style: TextStyle(
                            color: tokens.textPrimary.withValues(alpha: 0.92),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // 4. 极客调试面板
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
          ],
        ),
      ),
    );
  }
}
