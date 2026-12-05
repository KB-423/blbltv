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
import '../providers/player_provider.dart';
import '../widgets/tv_player_controls.dart';
import '../widgets/tv_player_debug_overlay.dart';
import '../widgets/tv_quality_panel.dart';
import '../widgets/tv_part_drawer.dart';
import '../widgets/tv_seek_hud.dart';

/// TV 全屏视频播放器屏幕
/// 分层焦点模型：
/// 1. 播放器主体：独立 Focus 组件。
///    - 左右键（短按/长按）：视频快退/快进（带屏幕 HUD）；
///    - OK / Enter 键：播放/暂停；
///    - 向下键 (Down)：唤出控制栏并将焦点平滑交接到底部控制栏；
///    - 返回键 (Back/Escape)：退出播放器。
/// 2. 底部控制栏：独立的横向行。
///    - 左右键：在同行内各个按钮（播放、快退、快进、统计、画质）之间平移；
///    - 向上键 (Up)：切回播放器主体；
///    - 返回键 (Back)：收起控制栏并交回焦点给播放器主体；
///    - 超时自动隐藏时：焦点自愈回播播放器主体。
/// 3. 画质选择面板：独立 FocusScope。
///    - 挂载立即落焦当前画质，上下键顺畅切换；
///    - 返回键或向左键收起，焦点交接回底部画质按钮。
class TvPlayerScreen extends ConsumerStatefulWidget {
  final String bvid;

  const TvPlayerScreen({super.key, required this.bvid});

  @override
  ConsumerState<TvPlayerScreen> createState() => _TvPlayerScreenState();
}

class _TvPlayerScreenState extends ConsumerState<TvPlayerScreen>
    with WidgetsBindingObserver {
  // 播放器主体专属 FocusNode
  final FocusNode _videoFocusNode = FocusNode(debugLabel: 'TvVideoPlayer');

  // 控制栏各主要入口专用 FocusNode，用于精确交接焦点
  final FocusNode _playPauseFocusNode = FocusNode(debugLabel: 'TvPlayPauseBtn');
  final FocusNode _qualityFocusNode = FocusNode(debugLabel: 'TvQualityBtn');
  final FocusNode _partBtnFocusNode = FocusNode(debugLabel: 'TvPartBtn');

  // 长按快进快退状态机
  bool _isSeekingLongPress = false;
  Duration _currentSeekTarget = Duration.zero;
  bool _isSeekForward = true;
  Timer? _longPressSeekTimer;
  DateTime? _seekStartTime;
  int _accumulatedSeekSeconds = 0;

  // 退出状态锁，防止并发调用退出
  bool _isExiting = false;

  // 播放器控制器引用（用于退出时安全销毁，严禁在 dispose 中使用 ref.read 导致 Provider 幽灵复活）
  PlayerNotifier? _playerNotifier;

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
      ref.read(playerProvider(widget.bvid).notifier).toggleControls();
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
    _partBtnFocusNode.dispose();
    // 退出界面组件树卸载时，主动停止并销毁播放器实例
    // 注意：严禁在 dispose() 中执行 ref.read(playerProvider(...))，否则会导致 Riverpod 重新创建全新孤儿实例并在后台无限拉流播放
    _playerNotifier?.disposePlayer();
    _playerNotifier = null;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final notifier = ref.read(playerProvider(widget.bvid).notifier);
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      // 当 TV 熄屏、切换信号源或转入后台时，主动暂停、存盘并上报进度，掐断后台播放
      notifier.pause();
      notifier.saveCurrentProgress();
      notifier.reportHistoryHeartbeat();
    } else if (state == AppLifecycleState.resumed) {
      // 重新回到前台，恢复遥控器焦点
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

  /// 启动长按快进/快退检测与累积推进
  void _startLongPressSeek(
    bool isForward,
    dynamic playerState,
    dynamic notifier,
  ) {
    _longPressSeekTimer?.cancel();
    _isSeekForward = isForward;
    _seekStartTime = DateTime.now();
    _currentSeekTarget = notifier.currentPosition;
    _accumulatedSeekSeconds = isForward ? 10 : -10;
    _isSeekingLongPress = false;

    // 按住超过 280ms 自动转入长按连续快进模式
    _longPressSeekTimer = Timer(const Duration(milliseconds: 280), () {
      if (!mounted) return;
      setState(() {
        _isSeekingLongPress = true;
      });

      // 每 150ms 连续步进，按住越久步长递增加速 (10s -> 20s -> 30s)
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

  /// 松开快进/快退按键：长按则一次性向底层提交 seek，短按则轻跳 10 秒
  void _finishLongPressSeek(dynamic notifier) {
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
    final playerState = ref.watch(playerProvider(widget.bvid));
    final notifier = ref.read(playerProvider(widget.bvid).notifier);
    _playerNotifier = notifier;
    final showDebugOverlay = ref.watch(playerDebugOverlayProvider);
    final isKernelBound = ref.watch(
      globalPlayerManagerProvider.select(
        (s) => s.activeOwnerId == 'player:${widget.bvid}',
      ),
    );
    final hasKernelVideo =
        isKernelBound &&
        ref.read(globalPlayerManagerProvider.notifier).hasVideoEngine;

    // 焦点自愈 1：控制栏收起归还给视频主体；通过菜单/快捷键呼出控制栏时自动落焦至核心控制按钮
    ref.listen(playerProvider(widget.bvid).select((s) => s.showControls), (
      prev,
      showControls,
    ) {
      if (prev == true && !showControls) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _videoFocusNode.requestFocus();
          }
        });
      } else if (prev == false && showControls) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final s = ref.read(playerProvider(widget.bvid));
          if (!s.showQualityPanel &&
              !s.showPartDrawer &&
              _playPauseFocusNode.canRequestFocus) {
            _playPauseFocusNode.requestFocus();
          }
        });
      }
    });

    // 焦点自愈 2：当画质面板关闭时，将焦点交接回底部控制栏画质按钮（若控制栏在）或播放器主体
    ref.listen(playerProvider(widget.bvid).select((s) => s.showQualityPanel), (
      prev,
      showQuality,
    ) {
      if (prev == true && !showQuality) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            final isControlsShowing = ref
                .read(playerProvider(widget.bvid))
                .showControls;
            if (isControlsShowing) {
              _qualityFocusNode.requestFocus();
            } else {
              _videoFocusNode.requestFocus();
            }
          }
        });
      }
    });

    // 焦点自愈 3：当选集抽屉关闭时，将焦点交接回选集按钮或播放器主体
    ref.listen(playerProvider(widget.bvid).select((s) => s.showPartDrawer), (
      prev,
      showDrawer,
    ) {
      if (prev == true && !showDrawer) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            final isControlsShowing = ref
                .read(playerProvider(widget.bvid))
                .showControls;
            if (isControlsShowing) {
              _partBtnFocusNode.requestFocus();
            } else {
              _videoFocusNode.requestFocus();
            }
          }
        });
      }
    });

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
            playerState.showPartDrawer ||
            playerState.showQualityPanel ||
            playerState.showControls,
        onBack: () {
          if (playerState.showPartDrawer) {
            notifier.closePartDrawer();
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
              // 1. 播放器主体（视频渲染与独立焦点组件）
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

              // 2. 播放器中央轻量缓冲指示器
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

              // 3. 播放器极客调试信息面板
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

              // 4. 大屏长按快进/快退沉浸式 HUD 浮层 (松开定位)
              if (_isSeekingLongPress)
                TvSeekHUD(
                  isForward: _isSeekForward,
                  targetPosition: _currentSeekTarget,
                  duration: playerState.duration,
                  accumulatedSeconds: _accumulatedSeekSeconds,
                ),

              // 5. 错误重试界面
              if (playerState.error != null && !playerState.isLoading)
                Center(
                  child: TvErrorView(
                    error: playerState.error!,
                    onRetry: () => notifier.retry(),
                  ),
                ),

              // 6. 播放器控制栏浮层 (独立横向行)
              TvAnimatedOverlaySwitcher(
                visible: playerState.showControls,
                debugKey: 'player.controls',
                duration: tokens.motionMedium,
                slideOffset: const Offset(0, 0.035),
                child: TvPlayerControls(
                  title: playerState.title.isNotEmpty
                      ? playerState.title
                      : '加载中...',
                  bvid: widget.bvid,
                  isPlaying: playerState.isPlaying,
                  position: playerState.position,
                  duration: playerState.duration,
                  currentQn: playerState.currentQn,
                  qualities: playerState.qualities,
                  showDebugOverlay: showDebugOverlay,
                  onlineCount: playerState.onlineCount,
                  hasParts: playerState.parts.length > 1,
                  currentPart: playerState.currentPartIndex + 1,
                  isLiked: playerState.isLiked,
                  playPauseFocusNode: _playPauseFocusNode,
                  qualityFocusNode: _qualityFocusNode,
                  partBtnFocusNode: _partBtnFocusNode,
                  onFocusVideo: () {
                    _videoFocusNode.requestFocus();
                  },
                  onUserInteraction: () {
                    notifier.showControlsTemporarily();
                  },
                  onToggleDebugOverlay: () {
                    ref.read(playerDebugOverlayProvider.notifier).toggle();
                  },
                  onTogglePlay: notifier.togglePlay,
                  onSeekBackward: () => notifier.seekBackward(seconds: 10),
                  onSeekForward: () => notifier.seekForward(seconds: 10),
                  onLongSeekBackward: () => notifier.seekBackward(seconds: 30),
                  onLongSeekForward: () => notifier.seekForward(seconds: 30),
                  onOpenQuality: notifier.openQualityPanel,
                  onOpenPartDrawer: notifier.openPartDrawer,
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
                  onBack: () {
                    // 点击控制栏返回按钮：第 0 毫秒立即掐断音频
                    notifier.pauseAndStopAudio();
                    _safeNavigateBack(context, RoutePaths.home);
                  },
                ),
              ),

              // 7. 侧边弹出式画质选择面板 (独立 FocusScope)
              TvAnimatedOverlaySwitcher(
                visible: playerState.showQualityPanel,
                debugKey: 'player.quality',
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

              // 8. 侧边弹出式分 P 选集抽屉 (独立 FocusScope)
              TvAnimatedOverlaySwitcher(
                visible: playerState.showPartDrawer,
                debugKey: 'player.parts',
                duration: tokens.motionMedium,
                slideOffset: const Offset(0.035, 0),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    GestureDetector(
                      onTap: notifier.closePartDrawer,
                      child: const ColoredBox(color: Colors.black45),
                    ),
                    Positioned(
                      top: 0,
                      right: 0,
                      bottom: 0,
                      child: TvPartDrawer(
                        parts: playerState.parts,
                        currentPartIndex: playerState.currentPartIndex,
                        onSelectPart: notifier.changePart,
                        onClose: notifier.closePartDrawer,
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
