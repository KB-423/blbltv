import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/tv_theme.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../router/route_paths.dart';
import '../../../../widgets/tv_image.dart';
import '../../../../widgets/tv_status_view.dart';
import '../providers/user_content_provider.dart';

/// TV 用户历史记录选项卡（Cinema Liquid Glass v2 · 3 列宽松无框大剧照 + 封面底缘发光进度线）
class TvHistoryTab extends ConsumerWidget {
  const TvHistoryTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(userHistoryProvider);

    return historyAsync.when(
      loading: () => const TvLoadingView(message: '正在加载观看历史...'),
      error: (err, _) => TvErrorView(
        error: err.toString(),
        onRetry: () => ref.invalidate(userHistoryProvider),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const TvEmptyView(message: '暂无观看历史记录');
        }

        return GridView.builder(
          cacheExtent: 720,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            childAspectRatio: 1.24,
            crossAxisSpacing: 26,
            mainAxisSpacing: 22,
          ),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            final double progressRatio = (item.progress > 0 && item.duration > 0)
                ? (item.progress / item.duration).clamp(0.0, 1.0)
                : 0.0;
            final String progressText = Formatters.formatProgress(
              item.progress,
              item.duration,
            );

            return TvFocusable(
              autofocus: index == 0,
              enableEffects: false,
              onSelect: () {
                context.push(RoutePaths.playerWithBvid(item.bvid));
              },
              builder: (context, isFocused, child) {
                return AnimatedScale(
                  scale: isFocused ? 1.045 : 1.0,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. 纯净 16:9 无边框大剧照 + 底缘发光细线进度条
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
                              TvImage(
                                imageUrl: item.cover,
                                fit: BoxFit.cover,
                              ),
                              Positioned.fill(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.transparent,
                                        Colors.black.withValues(alpha: 0.68),
                                      ],
                                      stops: const [0.58, 1.0],
                                    ),
                                  ),
                                ),
                              ),
                              if (item.duration > 0)
                                Positioned(
                                  right: 10,
                                  bottom: 10,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.56),
                                      borderRadius: BorderRadius.circular(
                                        TvTheme.radiusPill,
                                      ),
                                    ),
                                    child: Text(
                                      Formatters.formatDuration(item.duration),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              if (progressRatio > 0)
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 0,
                                  child: Container(
                                    height: 3.5,
                                    color: Colors.white.withValues(alpha: 0.22),
                                    child: FractionallySizedBox(
                                      alignment: Alignment.centerLeft,
                                      widthFactor: progressRatio,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.white
                                                  .withValues(alpha: 0.8),
                                              blurRadius: 8,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 10),

                      // 2. 下方无框留白排版：标题 + 单行作者与进度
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
                                    fontSize: 14.5,
                                    fontWeight: isFocused
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    height: 1.3,
                                  ),
                                  child: Text(
                                    item.title,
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
                                  '${item.authorName.isNotEmpty ? item.authorName : 'Bilibili UP主'} · $progressText',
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
          },
        );
      },
    );
  }
}
