import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/player/global_player_manager.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../player/presentation/pgc/tv_pgc_player.dart';
import '../../../player/presentation/providers/player_provider.dart';
import '../../../player/presentation/widgets/tv_player_debug_overlay.dart';
import '../providers/bangumi_player_provider.dart';

/// TV 全屏番剧/影视播放器界面
/// 统一托管给 [TvPgcPlayer]，按视频类型内聚控制层、焦点流与弹幕，
/// 并在退出第 0 毫秒强制掐断音频、落盘集数与进度并释放硬解资源。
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
    _videoFocusNode.dispose();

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

  @override
  Widget build(BuildContext context) {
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
                speed: ref.watch(
                  globalPlayerManagerProvider.select((s) => s.speed),
                ),
                currentQn: playerState.currentQn,
                qualities: playerState.qualities,
                currentPlayUrl: playerState.currentPlayUrl,
                error: playerState.error,
                renderVideoViewport: hasKernelVideo || isHdrSurfaceActive,
                canvasFocusNode: _videoFocusNode,
                initialShowControls: playerState.showControls,
                onOverlayVisibilityChanged: (visible) {
                  if (!visible && playerState.showControls) {
                    notifier.hideControls();
                  } else if (visible && !playerState.showControls) {
                    notifier.showControlsTemporarily();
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
                onRetry: notifier.retry,
              ),
            ),

            // 2. 极客调试面板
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
