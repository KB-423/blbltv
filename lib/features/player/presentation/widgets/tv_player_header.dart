import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_ui/tv_ui.dart';

/// TV 播放器顶部信息栏组件
/// - 返回按钮 (支持遥控器落焦与轻触)
/// - 标题与标签 (番剧话数、分P号、直播状态)
/// - 实时在看人数
/// - 实时时间时钟
class TvPlayerHeader extends StatefulWidget {
  final String title;
  final String? subtitle;
  final String? badgeText;
  final Color? badgeColor;
  final String? onlineCount;
  final VoidCallback onBack;
  final FocusNode? backButtonFocusNode;

  const TvPlayerHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.badgeText,
    this.badgeColor,
    this.onlineCount,
    required this.onBack,
    this.backButtonFocusNode,
  });

  @override
  State<TvPlayerHeader> createState() => _TvPlayerHeaderState();
}

class _TvPlayerHeaderState extends State<TvPlayerHeader> {
  late String _currentTimeString;
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    _updateClock();
    _clockTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) {
        setState(_updateClock);
      }
    });
  }

  void _updateClock() {
    final now = DateTime.now();
    final hour = now.hour.toString().padLeft(2, '0');
    final minute = now.minute.toString().padLeft(2, '0');
    _currentTimeString = '$hour:$minute';
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return Container(
      padding: EdgeInsetsDirectional.fromSTEB(
        tokens.pageInset,
        26,
        tokens.pageInset,
        28,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            tokens.canvas.withValues(alpha: 0.78),
            tokens.canvas.withValues(alpha: 0.34),
            Colors.transparent,
          ],
          stops: const [0.0, 0.56, 1.0],
        ),
      ),
      child: Row(
        children: [
          // 遥控器可聚焦返回胶囊按钮
          TvButton(
            stableKey: 'player.header.back',
            variant: TvButtonVariant.text,
            focusNode: widget.backButtonFocusNode,
            onClick: widget.onBack,
            leading: const Icon(Icons.arrow_back_rounded, size: 16),
            child: const Text('返回'),
          ),
          const SizedBox(width: 20),

          // 标题与标签
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    if (widget.badgeText != null &&
                        widget.badgeText!.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          color: (widget.badgeColor ?? tokens.accent)
                              .withValues(alpha: 0.18),
                          borderRadius: tokens.cardRadius,
                          border: Border.all(
                            color: widget.badgeColor ?? tokens.accent,
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          widget.badgeText!,
                          style: TextStyle(
                            color: widget.badgeColor ?? tokens.accent,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                    Expanded(
                      child: Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                if (widget.subtitle != null && widget.subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    widget.subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: tokens.textSecondary, fontSize: 13),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 16),

          // 在线在看人数
          if (widget.onlineCount != null && widget.onlineCount!.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: tokens.glass,
                borderRadius: tokens.pillRadius,
                border: Border.all(color: tokens.hairline),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.visibility_rounded,
                    size: 13,
                    color: tokens.textSecondary,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '${widget.onlineCount} 人在看',
                    style: TextStyle(
                      color: tokens.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
          ],

          // 实时时钟
          Text(
            _currentTimeString,
            style: TextStyle(
              color: tokens.textSecondary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}
