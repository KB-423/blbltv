import 'package:flutter/material.dart';

import '../../../../core/theme/tv_theme.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../models/video/video_item_model.dart';
import '../../../../widgets/tv_image.dart';

/// TV 无边框影院大剧照视频卡片 (Cinema Liquid Glass v2)
/// 去盒化设计：纯净 16:9 悬浮圆角封面 + 唯一纯白漫反射焦点晕环 + 下方留白无框排版
class TvVideoCard extends StatelessWidget {
  final VideoItemModel video;
  final VoidCallback? onPlay;
  final ValueChanged<bool>? onFocusChange;
  final TvDirectionCallback? onDirection;
  final bool autofocus;
  final FocusNode? focusNode;

  const TvVideoCard({
    super.key,
    required this.video,
    this.onPlay,
    this.onFocusChange,
    this.onDirection,
    this.autofocus = false,
    this.focusNode,
  });

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      focusNode: focusNode,
      autofocus: autofocus,
      enableEffects: false,
      onSelect: onPlay,
      onFocusChange: onFocusChange,
      onDirection: onDirection,
      builder: (context, isFocused, child) {
        return AnimatedScale(
          scale: isFocused ? 1.045 : 1.0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. 纯净 16:9 无边框悬浮影院剧照
              AspectRatio(
                aspectRatio: 16 / 9,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  decoration: TvTheme.cinemaPosterDecoration(
                    isFocused: isFocused,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      TvNetworkImage(imageUrl: video.pic),
                      // 轻盈底缘渐隐遮罩
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.72),
                              ],
                              stops: const [0.55, 1.0],
                            ),
                          ),
                        ),
                      ),
                      // 底部极简信息浮标（播放量 + 时长）
                      Positioned(
                        left: 10,
                        right: 10,
                        bottom: 8,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            if (video.stat != null)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.play_arrow_rounded,
                                    size: 14,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    Formatters.formatCount(video.stat!.view),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              )
                            else
                              const SizedBox.shrink(),
                            if (video.duration > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.58),
                                  borderRadius:
                                      BorderRadius.circular(TvTheme.radiusPill),
                                ),
                                child: Text(
                                  Formatters.formatDuration(video.duration),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 10),

              // 2. 下方无边框纯粹大屏排版（标题 + 作者）
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Flexible(
                        child: AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutCubic,
                          style: TextStyle(
                            color: isFocused
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.86),
                            fontSize: 14,
                            fontWeight:
                                isFocused ? FontWeight.w700 : FontWeight.w600,
                            height: 1.32,
                          ),
                          child: Text(
                            video.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        style: TextStyle(
                          color: isFocused
                              ? Colors.white.withValues(alpha: 0.78)
                              : TvTheme.tvTextSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                        child: Text(
                          video.owner?.name ?? 'Bilibili UP主',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
      child: const SizedBox.shrink(),
    );
  }
}
