import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/player/global_player_manager.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../widgets/tv_image.dart';
import '../../../main/presentation/widgets/tv_top_bar.dart';
import '../tv_media_dispatcher.dart';
import '../providers/player_provider.dart';
import '../ugc/tv_ugc_player.dart';
import '../ugc/tv_ugc_player_contract.dart';
import '../widgets/tv_player_debug_overlay.dart';

/// TV 全屏普通视频播放器屏幕（统一托管给 [TvUgcPlayer] 高内聚管理）
class TvPlayerScreen extends ConsumerStatefulWidget {
  final String bvid;
  final String? coverUrl;

  const TvPlayerScreen({super.key, required this.bvid, this.coverUrl});

  @override
  ConsumerState<TvPlayerScreen> createState() => _TvPlayerScreenState();
}

class _TvPlayerScreenState extends ConsumerState<TvPlayerScreen>
    with WidgetsBindingObserver {
  final FocusNode _videoFocusNode = FocusNode(debugLabel: 'TvVideoPlayer');
  bool _isExiting = false;
  PlayerNotifier? _playerNotifier;
  TvUgcPlayMode _playMode = TvUgcPlayMode.sequential;
  int _currentCdnIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _videoFocusNode.canRequestFocus) {
        _videoFocusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _videoFocusNode.dispose();
    // 退出界面组件树卸载时，主动停止并销毁播放器实例（严禁在 dispose 中使用 ref.read）
    _playerNotifier?.disposePlayer();
    _playerNotifier = null;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final notifier = _playerNotifier;
    if (notifier == null) return;
    // 后台暂停与前台自动续播交由原生 MainActivity.onStop/onStart -> TvMedia3PlayerManager 处理，
    // 避免 Dart 侧在 inactive 阶段提前 pause() 覆盖 wasPlayingBeforeBackground 状态。
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      notifier.saveCurrentProgress();
      notifier.reportHistoryHeartbeat();
    } else if (state == AppLifecycleState.resumed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _videoFocusNode.canRequestFocus) {
          _videoFocusNode.requestFocus();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final playerState = ref.watch(playerProvider(widget.bvid));
    final notifier = ref.read(playerProvider(widget.bvid).notifier);
    _playerNotifier = notifier;
    notifier.onAutoPlayNextVideo = (nextVideo) {
      if (!mounted || _isExiting) return;
      TvMediaDispatcher.openUgc(
        context,
        nextVideo.bvid,
        coverUrl: nextVideo.pic,
        replace: true,
      );
    };
    final showDebugOverlay = ref.watch(playerDebugOverlayProvider);
    final isKernelBound = ref.watch(
      globalPlayerManagerProvider.select(
        (s) => s.activeOwnerId == 'player:${widget.bvid}',
      ),
    );
    final isFirstFrameRendered = ref.watch(
      globalPlayerManagerProvider.select((s) => s.isFirstFrameRendered),
    );
    final hasKernelError = ref.watch(
      globalPlayerManagerProvider.select((s) => s.error != null),
    );
    final bool isLiveVideoReady =
        isKernelBound && isFirstFrameRendered && !hasKernelError;
    final hasKernelVideo =
        isKernelBound &&
        ref.read(globalPlayerManagerProvider.notifier).hasVideoEngine;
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
            // 0. 首帧就绪前的不透明目标视频封面占位层，防止透明宿主透出下层推荐页原视频封面
            if (!isLiveVideoReady)
              Positioned.fill(
                key: const ValueKey('standalone_player_cover_placeholder'),
                child: ColoredBox(
                  color: Colors.black,
                  child: (widget.coverUrl != null && widget.coverUrl!.isNotEmpty)
                      ? TvImage(
                          imageUrl: widget.coverUrl!,
                          fit: BoxFit.cover,
                          isBackground: true,
                        )
                      : const SizedBox.expand(),
                ),
              ),

            // 1. 统一 UGC 整页播放器（画面 + 实时弹幕 + OK 状态机 + 底部卡片组 + 右侧透明选项栈）
            Positioned.fill(
              child: TvUgcPlayer(
                key: ValueKey('fullscreen_ugc_player_${widget.bvid}'),
                renderVideoViewport: hasKernelVideo || isHdrSurfaceActive,
                canvasFocusNode: _videoFocusNode,
                initialShowControls: playerState.showControls,
                onOverlayVisibilityChanged: (visible) {
                  // 仅同步收起状态；绝不调用 showControlsTemporarily() 启动第二个冲突定时器
                  final currentShowControls =
                      ref.read(playerProvider(widget.bvid)).showControls;
                  if (!visible && currentShowControls) {
                    notifier.hideControls();
                  }
                },
                data: TvUgcPlayerData(
                  bvid: widget.bvid,
                  cid: playerState.cid,
                  title: playerState.title.isNotEmpty
                      ? playerState.title
                      : '加载中...',
                  onlineCount: playerState.onlineCount,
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
                  hasLike: playerState.isLiked,
                  parts: playerState.parts,
                  currentPartIndex: playerState.currentPartIndex,
                  cdnLines: [
                    if (playerState.currentUrl.isNotEmpty)
                      TvUgcCdnLine(
                        label:
                            '主线路 (${Uri.tryParse(playerState.currentUrl)?.host ?? "CDN"})',
                        url: playerState.currentUrl,
                      ),
                    for (var i = 0; i < playerState.videoFallbackUrls.length; i++)
                      TvUgcCdnLine(
                        label:
                            '备用线路 ${i + 1} (${Uri.tryParse(playerState.videoFallbackUrls[i])?.host ?? "CDN"})',
                        url: playerState.videoFallbackUrls[i],
                      ),
                  ],
                  currentCdnIndex: _currentCdnIndex,
                  playMode: _playMode,
                  error: playerState.error,
                ),
                actions: TvUgcPlayerActions(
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
                  onToggleLike: notifier.toggleLike,
                  onTriple: () async {
                    final ok = await notifier.doTriple();
                    if (context.mounted && ok) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('一键三连成功！感谢支持！'),
                          duration: Duration(seconds: 2),
                        ),
                      );
                    }
                  },
                  onSelectQuality: notifier.changeQuality,
                  onSelectSpeed: (s) {
                    ref
                        .read(globalPlayerManagerProvider.notifier)
                        .setRateFor('player:${widget.bvid}', s);
                  },
                  onSelectPlayMode: (mode) {
                    setState(() => _playMode = mode);
                    notifier.setPlayMode(mode);
                  },
                  onSelectCdnLine: (idx) {
                    setState(() => _currentCdnIndex = idx);
                    notifier.selectCdnLine(idx);
                  },
                  onSelectPart: notifier.changePart,
                  onSelectCollectionVideo: (video) {
                    TvMediaDispatcher.openUgc(
                      context,
                      video.bvid,
                      coverUrl: video.pic,
                      replace: true,
                    );
                  },
                  onSelectVideo: (video) {
                    TvMediaDispatcher.openUgc(
                      context,
                      video.bvid,
                      coverUrl: video.pic,
                      replace: true,
                    );
                  },
                  onRetry: notifier.retry,
                ),
              ),
            ),

            // 2. 右上角头像与时间（与播放器悬浮控制层同步显隐）
            const TvStandalonePlayerStatusOverlay(),

            // 3. 调试信息面板
            if (showDebugOverlay)
              Positioned(
                top: 20,
                left: 20,
                child: TvPlayerDebugOverlay(
                  title: playerState.title,
                  qn: playerState.currentQn,
                  cdnUrl: playerState.currentUrl,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
