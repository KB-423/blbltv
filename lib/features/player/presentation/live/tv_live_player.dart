import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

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
        if (mounted) {
          setState(() {});
        }
      },
      onAnyOverlayVisibilityChanged: (visible) =>
          widget.onOverlayVisibilityChanged?.call(visible),
      onAutoHide: _requestCanvasFocusNextFrame,
    );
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
    FocusManager.instance.removeListener(_handleOverlayFocusActivity);
    _dismissActiveModalRoute();
    _overlay.dispose();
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

  bool _handleKeyEvent(KeyEvent event) {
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

  Future<void> _pushModalRoute(TvModalOverlayRoute<void> route) async {
    if (_overlay.modalVisible || !mounted) return;
    _overlay.openModal(returnFocusKey: TvFocusRuntime.current?.currentTargetKey);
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
    late final TvModalOverlayRoute<void> route;
    void close() {
      if (route.isActive) {
        route.navigator?.pop();
      }
    }

    route = TvRightSheetRoute.single(
      scopeKey: 'live.right.detail',
      onClose: close,
      builder: (_, entryFocusNode) => TvRightInfoCard(
        groupKey: 'live.detail.group',
        title: widget.title,
        metadataLines: [
          '主播：${widget.uname.isNotEmpty ? widget.uname : "未知"}',
          '房间号：${widget.roomId}',
        ],
        closeStableKey: 'live.right.close',
        closeLabel: '关闭',
        entryFocusNode: entryFocusNode,
        onClose: close,
      ),
    );
    _pushModalRoute(route);
  }

  void _openQualitySheet() {
    if (widget.qualities.isEmpty || widget.onSelectQuality == null) return;
    late final TvModalOverlayRoute<void> route;
    void close() {
      if (route.isActive) {
        route.navigator?.pop();
      }
    }

    route = TvRightSheetRoute.single(
      scopeKey: 'live.right.quality',
      onClose: close,
      builder: (_, entryFocusNode) => TvRightOptionList(
        groupKey: 'live.quality.list',
        tileWidth: 248,
        spacing: 6,
        entryFocusNode: entryFocusNode,
        items: [
          for (final q in widget.qualities)
            TvRightOptionItem(
              stableKey: 'live.qn.${q.qn}',
              label: q.label,
              selected: q.qn == widget.currentQn,
              onSelect: () {
                widget.onSelectQuality?.call(q.qn);
                close();
              },
            ),
        ],
      ),
    );
    _pushModalRoute(route);
  }

  void _openShareQr() {
    late final TvModalOverlayRoute<void> route;
    void close() {
      if (route.isActive) {
        route.navigator?.pop();
      }
    }

    route = TvQrDialog.buildRoute(
      scopeKey: 'live.share.qr',
      title: '手机扫码观看直播',
      qrData: 'https://live.bilibili.com/${widget.roomId}',
      closeStableKey: 'live.right.close',
      onClose: close,
    );
    _pushModalRoute(route);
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

    return TvKeyScope(
      onKeyEvent: _handleKeyEvent,
      child: Stack(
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

        // 4. 极简通透直播控制浮层（无灰底、无外层容器；退场第 0 帧即失活焦点域与返回栈）
        TvOverlaySurface(
          visible: _isControlsOverlayShown,
          scopeKey: 'live.control.overlay',
          debugKey: 'live.controls.overlay',
          duration: tokens.motionFast,
          slideOffset: const Offset(0, 0.03),
          onBack: _closeAllOverlays,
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
      ],
      ),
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
