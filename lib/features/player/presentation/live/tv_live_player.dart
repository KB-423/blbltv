import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/player/player_overlay_state.dart';
import '../../../../core/player/tv_player_overlay_controller.dart';
import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../widgets/tv_status_view.dart';
import '../../../../widgets/tv_video_viewport.dart';
import '../../../live/data/repositories/live_repository.dart';

/// 直播间（LIVE）独立整页播放器
///
/// 与 [TvUgcPlayer] / [TvPgcPlayer] 共享同一套大屏视觉与焦点设计语言：
/// - 左上角纯净无装饰 Text（直播间标题 + 主播 / 在线人气）
/// - 底部无外层背景容器：圆形→胶囊互动行（暂停/播放、刷新、转发扫码、直播间详情）+ 功能行（画质、调试）
/// - 右侧透明 4px 垂直选项栈，打开时自动隐藏底部控制栏并可靠接管焦点
class TvLivePlayer extends StatefulWidget {
  final int roomId;
  final String title;
  final String uname;
  final String onlineCount;
  final String streamUrl;
  final int currentQn;
  final List<LiveQualityOption> qualities;
  final bool isPlaying;
  final bool isLoading;
  final bool isBuffering;
  final String? error;
  final bool renderVideoViewport;
  final FocusNode? canvasFocusNode;
  final bool showDebugOverlay;

  final VoidCallback onTogglePlay;
  final VoidCallback onRefreshStream;
  final ValueChanged<int>? onSelectQuality;
  final VoidCallback onToggleDebugOverlay;
  final VoidCallback onRetry;
  final ValueChanged<bool>? onOverlayVisibilityChanged;

  const TvLivePlayer({
    super.key,
    required this.roomId,
    required this.title,
    required this.uname,
    required this.onlineCount,
    this.streamUrl = '',
    this.currentQn = 10000,
    this.qualities = const [],
    required this.isPlaying,
    required this.isLoading,
    required this.isBuffering,
    this.error,
    this.renderVideoViewport = true,
    this.canvasFocusNode,
    this.showDebugOverlay = false,
    required this.onTogglePlay,
    required this.onRefreshStream,
    this.onSelectQuality,
    required this.onToggleDebugOverlay,
    required this.onRetry,
    this.onOverlayVisibilityChanged,
  });

  @override
  State<TvLivePlayer> createState() => _TvLivePlayerState();
}

class _TvLivePlayerState extends State<TvLivePlayer> {
  FocusNode? _ownedCanvasNode;
  final FocusNode _firstControlNode = FocusNode(debugLabel: 'LiveFirstControl');

  late final TvPlayerOverlayController _overlay;
  late final ValueNotifier<bool> _controlsActiveNotifier;
  TvModalOverlayRoute<void>? _activeModalRoute;

  bool get _isControlsOverlayShown =>
      _overlay.controlsVisible && !_overlay.modalVisible;

  FocusNode get _canvasNode =>
      widget.canvasFocusNode ?? (_ownedCanvasNode ??= FocusNode(debugLabel: 'TvLivePlayerCanvas'));

  bool get _hasAnyOverlay => _overlay.hasAnyOverlay;

  void _requestCanvasFocusNextFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _canvasNode.canRequestFocus) {
        _canvasNode.requestFocus();
      }
    });
  }

  void _syncGlobalOverlay() {
    if (!mounted) return;
    final isRouteCurrent = isRouteCurrentInHierarchy(context);
    _overlay.attachGlobalNotifier(
      maybeReadPlayerOverlayNotifier(context),
      active: true,
      isRouteCurrent: isRouteCurrent,
    );
  }

  String get _currentQualityLabel {
    for (final q in widget.qualities) {
      if (q.qn == widget.currentQn) return q.label;
    }
    return switch (widget.currentQn) {
      30000 => '杜比',
      25000 => '真彩 HDR',
      20000 => '4K',
      10000 => '原画',
      400 => '蓝光',
      250 => '超清',
      150 => '高清',
      80 => '流畅',
      _ => '原画',
    };
  }

  @override
  void initState() {
    super.initState();
    _overlay = TvPlayerOverlayController(
      ownerId: 'live:${widget.roomId}',
      onStateChanged: () {
        _controlsActiveNotifier.value = _isControlsOverlayShown;
        if (mounted) {
          setState(() {});
        }
      },
      onAnyOverlayVisibilityChanged: (visible) =>
          widget.onOverlayVisibilityChanged?.call(visible),
      onAutoHide: _requestCanvasFocusNextFrame,
    );
    _controlsActiveNotifier = ValueNotifier<bool>(_isControlsOverlayShown);
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
    FocusManager.instance.addListener(_handleOverlayFocusActivity);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncGlobalOverlay();
  }

  @override
  void didUpdateWidget(TvLivePlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) {
      _overlay.handlePlayingChanged(
        wasPlaying: oldWidget.isPlaying,
        isPlaying: widget.isPlaying,
      );
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    FocusManager.instance.removeListener(_handleOverlayFocusActivity);
    _dismissActiveModalRoute();
    _overlay.dispose();
    _controlsActiveNotifier.dispose();
    _firstControlNode.dispose();
    _ownedCanvasNode?.dispose();
    super.dispose();
  }

  void _handleOverlayFocusActivity() {
    if (!mounted) return;
    _overlay.handleFocusActivity(isPlaying: widget.isPlaying);
  }

  void _dismissActiveModalRoute() {
    final route = _activeModalRoute;
    if (route == null) return;
    _activeModalRoute = null;
    if (route.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route.isActive) {
          route.navigator?.removeRoute(route);
        }
      });
    }
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return false;
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.contextMenu ||
            event.logicalKey == LogicalKeyboardKey.keyF)) {
      if (_overlay.controlsVisible) {
        _closeAllOverlays();
      } else if (!_overlay.modalVisible) {
        _openControls();
      }
      return true;
    }
    _overlay.handleKeyActivity(event, isPlaying: widget.isPlaying);
    return false;
  }

  void _openControls({String? restoreFocusKey}) {
    _overlay.openControls(
      initialFocusKey: restoreFocusKey,
      isPlaying: widget.isPlaying,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final targetKey = restoreFocusKey;
      if (targetKey != null && targetKey.isNotEmpty) {
        Future<void>.microtask(() {
          if (!mounted || !_overlay.controlsVisible || _overlay.modalVisible) return;
          if (TvFocusRuntime.current?.focusTargetByKey(targetKey) == true) {
            return;
          }
          if (_firstControlNode.canRequestFocus) {
            _firstControlNode.requestFocus();
          }
        });
        return;
      }
      if (_firstControlNode.canRequestFocus) {
        _firstControlNode.requestFocus();
      }
    });
  }

  void _closeAllOverlays() {
    _dismissActiveModalRoute();
    _overlay.closeAll();
    _requestCanvasFocusNextFrame();
  }

  Future<void> _openModalOverlay({
    required String scopeKey,
    required WidgetBuilder builder,
  }) async {
    if (_overlay.modalVisible || !mounted) return;
    _overlay.openModal(returnFocusKey: TvFocusRuntime.current?.currentTargetKey);

    final route = TvModalOverlayRoute<void>(
      scopeKey: scopeKey,
      settings: RouteSettings(name: scopeKey),
      overlayBarrierColor: Colors.transparent,
      builder: builder,
    );
    _activeModalRoute = route;
    await Navigator.of(context, rootNavigator: false).push<void>(route);
    if (identical(_activeModalRoute, route)) {
      _activeModalRoute = null;
    }

    if (!mounted) return;
    final returnKey = _overlay.returnFocusKey;
    _overlay.closeModal(
      restoreControls: false,
      isPlaying: widget.isPlaying,
    );
    _openControls(restoreFocusKey: returnKey);
  }

  void _openDetail() {
    _openModalOverlay(
      scopeKey: 'live.right.detail',
      builder: (modalContext) {
        final modalTokens = TvDesignSystem.of(modalContext);
        void close() => Navigator.of(modalContext).maybePop();
        return Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.only(right: 40),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  width: 300,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: modalTokens.surfaceRaised.withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: modalTokens.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '主播：${widget.uname.isNotEmpty ? widget.uname : "未知"}',
                        style: TextStyle(color: modalTokens.textSecondary, fontSize: 12.5),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '房间号：${widget.roomId}',
                        style: TextStyle(color: modalTokens.textMuted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                _LiveRightCloseButton(onSelect: close),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openQualitySheet() {
    if (widget.qualities.isEmpty || widget.onSelectQuality == null) return;
    final hasActiveQuality = widget.qualities.any(
      (q) => q.qn == widget.currentQn,
    );
    _openModalOverlay(
      scopeKey: 'live.right.quality',
      builder: (modalContext) {
        void close() => Navigator.of(modalContext).maybePop();
        return Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.only(right: 40),
            child: TvFocusGroup(
              stableKey: 'live.quality.list',
              horizontalEdge: TvEdgeBehavior.stop,
              verticalEdge: TvEdgeBehavior.stop,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < widget.qualities.length; i++) ...[
                    if (i > 0) const SizedBox(height: 6),
                    _LiveOptionRow(
                      stableKey: 'live.qn.${widget.qualities[i].qn}',
                      label: widget.qualities[i].label,
                      selected: widget.qualities[i].qn == widget.currentQn,
                      autofocus: hasActiveQuality
                          ? widget.qualities[i].qn == widget.currentQn
                          : i == 0,
                      onSelect: () {
                        widget.onSelectQuality?.call(widget.qualities[i].qn);
                        close();
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _openShareQr() {
    _openModalOverlay(
      scopeKey: 'live.share.qr',
      builder: (modalContext) {
        final modalTokens = TvDesignSystem.of(modalContext);
        void close() => Navigator.of(modalContext).maybePop();
        return ColoredBox(
          color: modalTokens.shadow.withValues(alpha: 0.62),
          child: Center(
            child: Container(
              width: 320,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: modalTokens.surfaceRaised.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '手机扫码观看直播',
                    style: TextStyle(
                      color: modalTokens.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: modalTokens.focusFill,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: QrImageView(
                      data: 'https://live.bilibili.com/${widget.roomId}',
                      version: QrVersions.auto,
                      size: 168,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _LiveRightCloseButton(onSelect: close),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _resetAutoHideTimer() {
    _overlay.resetAutoHideTimer(isPlaying: widget.isPlaying);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final subtitleParts = <String>[
      if (widget.uname.isNotEmpty) widget.uname,
      if (widget.onlineCount.isNotEmpty) '${widget.onlineCount} 人气',
    ];
    final subtitleText = subtitleParts.join(' · ');

    return Stack(
      fit: StackFit.expand,
      children: [
        // 0. 起播前深色底板，避免路由切入与首帧渲染间隙出现白屏闪烁
        if (widget.isLoading || !widget.renderVideoViewport)
          ColoredBox(color: tokens.canvas),

        // 1. 直播视频画布
        TvFocusable(
          id: TvFocusId.playerCanvas,
          stableKey: 'live.player.canvas',
          focusNode: _canvasNode,
          autofocus: !_hasAnyOverlay,
          enableEffects: false,
          onSelect: _openControls,
          onDirection: (direction) {
            if (!_hasAnyOverlay &&
                (direction == TraversalDirection.down || direction == TraversalDirection.up)) {
              _openControls();
              return true;
            }
            return false;
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _hasAnyOverlay ? _closeAllOverlays : _openControls,
            child: Center(
              child: widget.renderVideoViewport
                  ? const TvVideoViewport(fit: BoxFit.contain)
                  : const SizedBox.shrink(),
            ),
          ),
        ),

        // 2. 缓冲动画
        if (widget.isLoading || widget.isBuffering)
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

        // 3. 错误视图
        if (widget.error != null && !widget.isLoading)
          Center(
            child: TvErrorView(error: widget.error!, onRetry: widget.onRetry),
          ),

        // 4. 极简通透直播控制浮层（无灰底、无外层容器）
        TvAnimatedOverlaySwitcher(
          visible: _overlay.controlsVisible && !_overlay.modalVisible,
          debugKey: 'live.controls.overlay',
          duration: tokens.motionFast,
          slideOffset: const Offset(0, 0.03),
          child: ValueListenableBuilder<bool>(
            valueListenable: _controlsActiveNotifier,
            builder: (context, isActive, child) {
              return TvFocusScope(
                stableKey: 'live.control.overlay',
                active: isActive,
                modal: true,
                capturesFocus: true,
                child: TvBackHandler(
                  enabled: isActive,
                  onBack: _closeAllOverlays,
                  child: child!,
                ),
              );
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                  Positioned(
                    top: 32,
                    left: 48,
                    right: 176,
                    child: IgnorePointer(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: tokens.textPrimary,
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              shadows: [
                                Shadow(
                                  color: tokens.shadow.withValues(alpha: 0.7),
                                  blurRadius: 8,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                          ),
                          if (subtitleText.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              subtitleText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: tokens.textPrimary.withValues(alpha: 0.85),
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                shadows: [
                                  Shadow(
                                    color: tokens.shadow.withValues(alpha: 0.7),
                                    blurRadius: 6,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 48,
                    right: 48,
                    bottom: 36,
                    child: TvFocusGroup(
                      stableKey: 'live.action.row',
                      horizontalEdge: TvEdgeBehavior.stop,
                      verticalEdge: TvEdgeBehavior.stop,
                      child: Row(
                        children: [
                          _LivePillButton(
                            stableKey: 'live.act.play',
                            focusNode: _firstControlNode,
                            autofocus: _overlay.returnFocusKey == null ||
                                _overlay.returnFocusKey == 'live.act.play',
                            icon: widget.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                            label: widget.isPlaying ? '暂停' : '播放',
                            onSelect: () {
                              _resetAutoHideTimer();
                              widget.onTogglePlay();
                            },
                          ),
                          const SizedBox(width: 12),
                          _LivePillButton(
                            stableKey: 'live.act.refresh',
                            autofocus: _overlay.returnFocusKey == 'live.act.refresh',
                            icon: Icons.refresh_rounded,
                            label: '刷新直播',
                            onSelect: () {
                              _resetAutoHideTimer();
                              widget.onRefreshStream();
                            },
                          ),
                          if (widget.qualities.isNotEmpty && widget.onSelectQuality != null) ...[
                            const SizedBox(width: 12),
                            _LivePillButton(
                              stableKey: 'live.act.quality',
                              autofocus: _overlay.returnFocusKey == 'live.act.quality',
                              icon: Icons.high_quality_rounded,
                              label: _currentQualityLabel,
                              onSelect: _openQualitySheet,
                            ),
                          ],
                          const SizedBox(width: 12),
                          _LivePillButton(
                            stableKey: 'live.act.share',
                            autofocus: _overlay.returnFocusKey == 'live.act.share',
                            icon: Icons.share_rounded,
                            label: '转发',
                            onSelect: _openShareQr,
                          ),
                          const SizedBox(width: 12),
                          _LivePillButton(
                            stableKey: 'live.act.detail',
                            autofocus: _overlay.returnFocusKey == 'live.act.detail',
                            icon: Icons.info_outline_rounded,
                            label: '直播间详情',
                            onSelect: _openDetail,
                          ),
                          const SizedBox(width: 12),
                          _LivePillButton(
                            stableKey: 'live.act.debug',
                            autofocus: _overlay.returnFocusKey == 'live.act.debug',
                            icon: Icons.bug_report_rounded,
                            label: widget.showDebugOverlay ? '隐藏调试' : '调试信息',
                            onSelect: () {
                              _resetAutoHideTimer();
                              widget.onToggleDebugOverlay();
                            },
                          ),
                          const Spacer(),
                          Text(
                            'LIVE · $_currentQualityLabel',
                            style: TextStyle(
                              color: tokens.textPrimary.withValues(alpha: 0.9),
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              shadows: [
                                Shadow(
                                  color: tokens.shadow.withValues(alpha: 0.7),
                                  blurRadius: 6,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _LivePillButton extends StatelessWidget {
  final String stableKey;
  final FocusNode? focusNode;
  final bool autofocus;
  final IconData icon;
  final String label;
  final VoidCallback onSelect;

  const _LivePillButton({
    required this.stableKey,
    this.focusNode,
    this.autofocus = false,
    required this.icon,
    required this.label,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return TvFocusable(
      stableKey: stableKey,
      focusNode: focusNode,
      autofocus: autofocus,
      enableEffects: false,
      onSelect: onSelect,
      builder: (context, focused, _) {
        return AnimatedContainer(
          duration: resolveTvMotion(context, tokens.motionFast),
          curve: tokens.enterCurve,
          height: 40,
          constraints: const BoxConstraints(minWidth: 40),
          padding: EdgeInsets.symmetric(horizontal: focused ? 14 : 10),
          decoration: BoxDecoration(
            color: focused
                ? tokens.focusFill
                : tokens.surfaceRaised.withValues(alpha: 0.75),
            borderRadius: tokens.pillRadius,
          ),
          child: AnimatedSize(
            duration: resolveTvMotion(context, tokens.motionFast),
            curve: tokens.enterCurve,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 19, color: focused ? tokens.canvas : tokens.textPrimary),
                if (focused) ...[
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      color: tokens.canvas,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
      child: const SizedBox.shrink(),
    );
  }
}

class _LiveOptionRow extends StatelessWidget {
  final String stableKey;
  final String label;
  final bool selected;
  final bool autofocus;
  final VoidCallback onSelect;

  const _LiveOptionRow({
    required this.stableKey,
    required this.label,
    required this.selected,
    required this.autofocus,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return TvFocusable(
      stableKey: stableKey,
      autofocus: autofocus,
      enableEffects: false,
      onSelect: onSelect,
      builder: (context, focused, _) {
        return Container(
          width: 248,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: focused
                ? tokens.focusFill
                : tokens.surfaceRaised.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: focused
                        ? tokens.canvas
                        : (selected ? tokens.accent : tokens.textPrimary),
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (selected)
                Icon(
                  Icons.check_rounded,
                  size: 18,
                  color: focused ? tokens.canvas : tokens.accent,
                ),
            ],
          ),
        );
      },
      child: const SizedBox.shrink(),
    );
  }
}

class _LiveRightCloseButton extends StatelessWidget {
  final VoidCallback onSelect;

  const _LiveRightCloseButton({required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return TvFocusable(
      stableKey: 'live.right.close',
      autofocus: true,
      enableEffects: false,
      onSelect: onSelect,
      builder: (context, focused, _) {
        return Container(
          width: 248,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: focused
                ? tokens.focusFill
                : tokens.surfaceRaised.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            '关闭',
            style: TextStyle(
              color: focused ? tokens.canvas : tokens.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      },
      child: const SizedBox.shrink(),
    );
  }
}
