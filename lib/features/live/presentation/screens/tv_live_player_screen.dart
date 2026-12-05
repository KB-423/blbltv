import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/player/global_player_manager.dart';
import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../router/route_paths.dart';
import '../../../../models/video/play_url_model.dart';
import '../../../../widgets/tv_status_view.dart';
import '../../../../widgets/tv_video_viewport.dart';
import '../../../player/presentation/providers/player_provider.dart';
import '../../../player/presentation/widgets/tv_player_controls.dart';
import '../../../player/presentation/widgets/tv_player_debug_overlay.dart';
import '../../data/models/live_room_item_model.dart';
import '../providers/live_player_provider.dart';

/// TV 全屏直播播放器界面
/// 遵循 10-foot TV 大屏规范：
/// - 纯 C 原生 OpenSL ES 音频驱动与 MediaCodec 硬件解码
/// - 动态控制条 5 秒自动淡出
/// - 遥控器单次返回键平滑出栈，第 0 毫秒切断音频
/// - 退出生命周期严格回收，组件 unmount 时释放解码资源
class TvLivePlayerScreen extends ConsumerStatefulWidget {
  final int roomId;
  final LiveRoomItemModel? room;

  const TvLivePlayerScreen({super.key, required this.roomId, this.room});

  @override
  ConsumerState<TvLivePlayerScreen> createState() => _TvLivePlayerScreenState();
}

class _TvLivePlayerScreenState extends ConsumerState<TvLivePlayerScreen>
    with WidgetsBindingObserver {
  final FocusNode _videoFocusNode = FocusNode(debugLabel: 'LiveVideoFocus');
  final FocusNode _playPauseFocusNode = FocusNode(
    debugLabel: 'LivePlayPauseBtn',
  );

  bool _isExiting = false;
  LivePlayerNotifier? _playerNotifier;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _videoFocusNode.requestFocus();
        if (widget.room != null) {
          ref
              .read(livePlayerProvider(widget.roomId).notifier)
              .setInitialRoomMeta(widget.room);
        }
      }
    });
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return false;
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.contextMenu ||
            event.logicalKey == LogicalKeyboardKey.keyF)) {
      ref.read(livePlayerProvider(widget.roomId).notifier).toggleControls();
      return true;
    }
    return false;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    WidgetsBinding.instance.removeObserver(this);
    _videoFocusNode.dispose();
    _playPauseFocusNode.dispose();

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

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final playerState = ref.watch(livePlayerProvider(widget.roomId));
    final notifier = ref.read(livePlayerProvider(widget.roomId).notifier);
    _playerNotifier = notifier;

    final showDebugOverlay = ref.watch(playerDebugOverlayProvider);
    final isKernelBound = ref.watch(
      globalPlayerManagerProvider.select(
        (s) => s.activeOwnerId == 'live:${widget.roomId}',
      ),
    );
    final hasKernelVideo =
        isKernelBound &&
        ref.read(globalPlayerManagerProvider.notifier).hasVideoEngine;

    // 焦点自愈：控制栏隐藏时将焦点安全归还视频画面；呼出时聚焦控制按钮
    ref.listen(
      livePlayerProvider(widget.roomId).select((s) => s.showControls),
      (prev, show) {
        if (prev == true && !show) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _videoFocusNode.requestFocus();
          });
        } else if (prev == false && show) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _playPauseFocusNode.canRequestFocus) {
              _playPauseFocusNode.requestFocus();
            }
          });
        }
      },
    );

    final title = playerState.title.isNotEmpty
        ? playerState.title
        : (widget.room?.title ?? '直播间 ${widget.roomId}');

    final subtitle = playerState.uname.isNotEmpty
        ? '主播: ${playerState.uname}'
        : (widget.room?.uname != null ? '主播: ${widget.room!.uname}' : '');

    return TvBackRoot(
      onNativePop: () {
        if (!_isExiting) {
          _isExiting = true;
          notifier.pauseAndStopAudio();
        }
      },
      child: TvBackHandler(
        enabled: playerState.showControls,
        onBack: notifier.hideControls,
        // 原生 Media3 SurfaceView 在 FlutterView 下层，宿主必须保持透明。
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Stack(
            fit: StackFit.expand,
            children: [
              // 1. 直播画面与独立焦点组件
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
                  if (direction == TraversalDirection.down ||
                      direction == TraversalDirection.up) {
                    notifier.showControlsTemporarily();
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) {
                        _playPauseFocusNode.requestFocus();
                      }
                    });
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
                    child: hasKernelVideo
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
                    title: '$title ($subtitle)',
                    qn: 10000,
                    cdnUrl: playerState.streamUrl,
                  ),
                ),

              // 4. 错误提示
              if (playerState.error != null && !playerState.isLoading)
                Center(
                  child: TvErrorView(
                    error: playerState.error!,
                    onRetry: () => notifier.retry(),
                  ),
                ),

              // 5. 直播控制栏 (isLive: true)
              TvAnimatedOverlaySwitcher(
                visible: playerState.showControls,
                debugKey: 'live.player.controls',
                duration: tokens.motionMedium,
                slideOffset: const Offset(0, 0.035),
                child: TvPlayerControls(
                  title: title,
                  subtitle: subtitle,
                  badgeText: '🔴 直播中',
                  badgeColor: Colors.redAccent,
                  onlineCount: playerState.onlineCount,
                  isLive: true,
                  isPlaying: playerState.isPlaying,
                  position: Duration.zero,
                  duration: Duration.zero,
                  currentQn: 10000,
                  qualities: const [VideoQualityItem(qn: 10000, desc: '原画')],
                  showDebugOverlay: showDebugOverlay,
                  playPauseFocusNode: _playPauseFocusNode,
                  onFocusVideo: () => _videoFocusNode.requestFocus(),
                  onUserInteraction: notifier.showControlsTemporarily,
                  onToggleDebugOverlay: () =>
                      ref.read(playerDebugOverlayProvider.notifier).toggle(),
                  onTogglePlay: notifier.togglePlay,
                  onSeekBackward: () {},
                  onSeekForward: () {},
                  onOpenQuality: () {},
                  onBack: () {
                    notifier.pauseAndStopAudio();
                    _safeNavigateBack(context, RoutePaths.live);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
