import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/player/global_player_manager.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../player/presentation/live/tv_live_player.dart';
import '../../../player/presentation/providers/player_provider.dart';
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

  bool _isExiting = false;
  LivePlayerNotifier? _playerNotifier;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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

  @override
  void dispose() {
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
      // 原生 Media3 SurfaceView 在 FlutterView 下层，宿主必须保持透明。
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // 1. 统一 LIVE 整页播放器
            Positioned.fill(
              child: TvLivePlayer(
                roomId: widget.roomId,
                title: title,
                uname: playerState.uname.isNotEmpty
                    ? playerState.uname
                    : (widget.room?.uname ?? ''),
                onlineCount: playerState.onlineCount,
                streamUrl: playerState.streamUrl,
                isPlaying: playerState.isPlaying,
                isLoading: playerState.isLoading,
                isBuffering: playerState.isBuffering,
                error: playerState.error,
                renderVideoViewport: hasKernelVideo,
                canvasFocusNode: _videoFocusNode,
                showDebugOverlay: showDebugOverlay,
                onTogglePlay: notifier.togglePlay,
                onRefreshStream: notifier.retry,
                onToggleDebugOverlay: () =>
                    ref.read(playerDebugOverlayProvider.notifier).toggle(),
                onRetry: notifier.retry,
              ),
            ),

            // 2. 极客调试面板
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
          ],
        ),
      ),
    );
  }
}
