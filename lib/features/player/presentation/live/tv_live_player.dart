import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../widgets/tv_status_view.dart';
import '../../../../widgets/tv_video_viewport.dart';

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
  final bool isPlaying;
  final bool isLoading;
  final bool isBuffering;
  final String? error;
  final bool renderVideoViewport;
  final FocusNode? canvasFocusNode;
  final bool showDebugOverlay;

  final VoidCallback onTogglePlay;
  final VoidCallback onRefreshStream;
  final VoidCallback onToggleDebugOverlay;
  final VoidCallback onRetry;

  const TvLivePlayer({
    super.key,
    required this.roomId,
    required this.title,
    required this.uname,
    required this.onlineCount,
    this.streamUrl = '',
    required this.isPlaying,
    required this.isLoading,
    required this.isBuffering,
    this.error,
    this.renderVideoViewport = true,
    this.canvasFocusNode,
    this.showDebugOverlay = false,
    required this.onTogglePlay,
    required this.onRefreshStream,
    required this.onToggleDebugOverlay,
    required this.onRetry,
  });

  @override
  State<TvLivePlayer> createState() => _TvLivePlayerState();
}

class _TvLivePlayerState extends State<TvLivePlayer> {
  FocusNode? _ownedCanvasNode;
  final FocusNode _firstControlNode = FocusNode(debugLabel: 'LiveFirstControl');
  final FocusNode _rightEntryNode = FocusNode(debugLabel: 'LiveRightEntry');

  Timer? _autoHideTimer;
  bool _showControls = false;
  bool _showDetail = false;
  bool _showShareQr = false;

  FocusNode get _canvasNode =>
      widget.canvasFocusNode ??
      (_ownedCanvasNode ??= FocusNode(debugLabel: 'TvLivePlayerCanvas'));

  bool get _hasAnyOverlay => _showControls || _showDetail || _showShareQr;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    _autoHideTimer?.cancel();
    _firstControlNode.dispose();
    _rightEntryNode.dispose();
    _ownedCanvasNode?.dispose();
    super.dispose();
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return false;
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.contextMenu ||
            event.logicalKey == LogicalKeyboardKey.keyF)) {
      if (_hasAnyOverlay) {
        _closeAllOverlays();
      } else {
        _openControls();
      }
      return true;
    }
    return false;
  }

  void _openControls() {
    setState(() {
      _showControls = true;
      _showDetail = false;
      _showShareQr = false;
    });
    _resetAutoHideTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _firstControlNode.canRequestFocus) {
        _firstControlNode.requestFocus();
      }
    });
  }

  void _closeAllOverlays() {
    _autoHideTimer?.cancel();
    setState(() {
      _showControls = false;
      _showDetail = false;
      _showShareQr = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _canvasNode.canRequestFocus) {
        _canvasNode.requestFocus();
      }
    });
  }

  void _openDetail() {
    _autoHideTimer?.cancel();
    setState(() {
      _showControls = false;
      _showShareQr = false;
      _showDetail = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _rightEntryNode.canRequestFocus) {
        _rightEntryNode.requestFocus();
      }
    });
  }

  void _openShareQr() {
    _autoHideTimer?.cancel();
    setState(() {
      _showControls = false;
      _showDetail = false;
      _showShareQr = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _rightEntryNode.canRequestFocus) {
        _rightEntryNode.requestFocus();
      }
    });
  }

  void _resetAutoHideTimer() {
    _autoHideTimer?.cancel();
    if (!_showControls) return;
    _autoHideTimer = Timer(const Duration(seconds: 5), () {
      if (mounted && _showControls && !_showDetail && !_showShareQr) {
        _closeAllOverlays();
      }
    });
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
                (direction == TraversalDirection.down ||
                    direction == TraversalDirection.up)) {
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
          visible: _showControls && !_showDetail && !_showShareQr,
          debugKey: 'live.controls.overlay',
          duration: tokens.motionFast,
          slideOffset: const Offset(0, 0.03),
          child: TvFocusScope(
            stableKey: 'live.control.overlay',
            modal: true,
            capturesFocus: true,
            child: TvBackHandler(
              enabled: true,
              onBack: _closeAllOverlays,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned(
                    top: 32,
                    left: 48,
                    right: 48,
                    child: IgnorePointer(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              shadows: [
                                Shadow(
                                  color: Color(0xB3000000),
                                  blurRadius: 8,
                                  offset: Offset(0, 1),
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
                              style: const TextStyle(
                                color: Color(0xD9FFFFFF),
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                shadows: [
                                  Shadow(
                                    color: Color(0xB3000000),
                                    blurRadius: 6,
                                    offset: Offset(0, 1),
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
                            autofocus: true,
                            icon: widget.isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            label: widget.isPlaying ? '暂停' : '播放',
                            onSelect: () {
                              _resetAutoHideTimer();
                              widget.onTogglePlay();
                            },
                          ),
                          const SizedBox(width: 12),
                          _LivePillButton(
                            stableKey: 'live.act.refresh',
                            icon: Icons.refresh_rounded,
                            label: '刷新直播',
                            onSelect: () {
                              _resetAutoHideTimer();
                              widget.onRefreshStream();
                            },
                          ),
                          const SizedBox(width: 12),
                          _LivePillButton(
                            stableKey: 'live.act.share',
                            icon: Icons.share_rounded,
                            label: '转发',
                            onSelect: _openShareQr,
                          ),
                          const SizedBox(width: 12),
                          _LivePillButton(
                            stableKey: 'live.act.detail',
                            icon: Icons.info_outline_rounded,
                            label: '直播间详情',
                            onSelect: _openDetail,
                          ),
                          const SizedBox(width: 12),
                          _LivePillButton(
                            stableKey: 'live.act.debug',
                            icon: Icons.bug_report_rounded,
                            label: widget.showDebugOverlay ? '隐藏调试' : '调试信息',
                            onSelect: () {
                              _resetAutoHideTimer();
                              widget.onToggleDebugOverlay();
                            },
                          ),
                          const Spacer(),
                          const Text(
                            'LIVE · 原画',
                            style: TextStyle(
                              color: Color(0xE6FFFFFF),
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              shadows: [
                                Shadow(
                                  color: Color(0xB3000000),
                                  blurRadius: 6,
                                  offset: Offset(0, 1),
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
        ),

        // 5. 右侧透明直播间详情栈
        if (_showDetail)
          TvFocusScope(
            stableKey: 'live.right.detail',
            modal: true,
            capturesFocus: true,
            child: TvBackHandler(
              enabled: true,
              onBack: _openControls,
              child: Align(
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
                          color: const Color(0xCC1C1F26),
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
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '主播：${widget.uname.isNotEmpty ? widget.uname : "未知"}',
                              style: const TextStyle(
                                color: Color(0xFFB8C0CC),
                                fontSize: 12.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '房间号：${widget.roomId}',
                              style: const TextStyle(
                                color: Color(0xFF949CA8),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      _LiveRightCloseButton(
                        focusNode: _rightEntryNode,
                        onSelect: _openControls,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

        // 6. 转发扫码弹窗
        if (_showShareQr)
          TvFocusScope(
            stableKey: 'live.share.qr',
            modal: true,
            capturesFocus: true,
            child: TvBackHandler(
              enabled: true,
              onBack: _openControls,
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.62),
                child: Center(
                  child: Container(
                    width: 320,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: const Color(0xF01C1F26),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          '手机扫码观看直播',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: QrImageView(
                            data: 'https://live.bilibili.com/${widget.roomId}',
                            version: QrVersions.auto,
                            size: 168,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _LiveRightCloseButton(
                          focusNode: _rightEntryNode,
                          onSelect: _openControls,
                        ),
                      ],
                    ),
                  ),
                ),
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
            color: focused ? Colors.white : const Color(0x991E2129),
            borderRadius: BorderRadius.circular(999),
          ),
          child: AnimatedSize(
            duration: resolveTvMotion(context, tokens.motionFast),
            curve: tokens.enterCurve,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 19,
                  color: focused ? const Color(0xFF14161C) : Colors.white,
                ),
                if (focused) ...[
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: const TextStyle(
                      color: Color(0xFF14161C),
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

class _LiveRightCloseButton extends StatelessWidget {
  final FocusNode focusNode;
  final VoidCallback onSelect;

  const _LiveRightCloseButton({
    required this.focusNode,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      stableKey: 'live.right.close',
      focusNode: focusNode,
      autofocus: true,
      enableEffects: false,
      onSelect: onSelect,
      builder: (context, focused, _) {
        return Container(
          width: 248,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: focused ? Colors.white : const Color(0xCC242730),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            '关闭',
            style: TextStyle(
              color: focused ? const Color(0xFF14161C) : Colors.white,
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
