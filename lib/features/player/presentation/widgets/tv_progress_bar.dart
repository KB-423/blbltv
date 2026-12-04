import 'package:flutter/material.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/utils/formatters.dart';

/// TV 播放器顶部宽幅发光进度条组件（Cinema Liquid Glass v2）
class TvProgressBar extends StatelessWidget {
  final Duration position;
  final Duration duration;
  final Duration? bufferedPosition;
  final double height;

  const TvProgressBar({
    super.key,
    required this.position,
    required this.duration,
    this.bufferedPosition,
    this.height = 6.0,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final double playedRatio = duration.inMilliseconds > 0
        ? (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;

    final double bufferRatio =
        (bufferedPosition != null && duration.inMilliseconds > 0)
        ? (bufferedPosition!.inMilliseconds / duration.inMilliseconds).clamp(
            0.0,
            1.0,
          )
        : 0.0;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: tokens.pageInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 进度条主体 (背景槽 + 缓冲层 + 发光纯白已播放轨)
          Container(
            height: height,
            decoration: BoxDecoration(
              color: tokens.hairline,
              borderRadius: BorderRadius.circular(height / 2),
            ),
            child: Stack(
              children: [
                if (bufferRatio > 0.0)
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: bufferRatio,
                    child: Container(
                      decoration: BoxDecoration(
                        color: tokens.glassStrong,
                        borderRadius: BorderRadius.circular(height / 2),
                      ),
                    ),
                  ),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: playedRatio,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: tokens.brandGlow,
                      borderRadius: BorderRadius.circular(height / 2),
                      boxShadow: [
                        BoxShadow(
                          color: tokens.accentCool.withValues(alpha: 0.45),
                          blurRadius: 12,
                          offset: const Offset(0, 0),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // 时间文字排布
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                Formatters.formatDuration(position.inSeconds),
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'monospace',
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                Formatters.formatDuration(duration.inSeconds),
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  fontFamily: 'monospace',
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
