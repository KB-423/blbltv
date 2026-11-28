import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/tv_theme.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../router/route_paths.dart';
import '../../../../widgets/tv_image.dart';
import '../../../../widgets/tv_status_view.dart';
import '../providers/user_content_provider.dart';

/// TV 我的追番选项卡（Cinema Liquid Glass v2 无边框 4 列宽松海报墙）
class TvBangumiTab extends ConsumerWidget {
  const TvBangumiTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bangumiAsync = ref.watch(userBangumiProvider);

    return bangumiAsync.when(
      loading: () => const TvLoadingView(message: '正在拉取追番列表...'),
      error: (err, _) => TvErrorView(
        error: err.toString(),
        onRetry: () => ref.invalidate(userBangumiProvider),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const TvEmptyView(message: '暂无追番记录');
        }

        return GridView.builder(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            childAspectRatio: 0.65,
            crossAxisSpacing: 24,
            mainAxisSpacing: 22,
          ),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];

            return TvFocusable(
              autofocus: index == 0,
              enableEffects: false,
              onSelect: () {
                if (item.seasonId > 0) {
                  context.push(
                    RoutePaths.bangumiPlayerWithSeasonId(item.seasonId),
                  );
                }
              },
              builder: (context, isFocused, child) {
                return AnimatedScale(
                  scale: isFocused ? 1.045 : 1.0,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 竖版纯净无框大海报
                      Expanded(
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
                              if (item.badge.isNotEmpty)
                                Positioned(
                                  top: 8,
                                  right: 8,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.64),
                                      borderRadius: BorderRadius.circular(
                                        TvTheme.radiusPill,
                                      ),
                                      border: Border.all(
                                        color:
                                            Colors.white.withValues(alpha: 0.18),
                                        width: 0.8,
                                      ),
                                    ),
                                    child: Text(
                                      item.badge,
                                      style: const TextStyle(
                                        color: TvTheme.vipGold,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              if (item.newEpTitle.isNotEmpty)
                                Positioned(
                                  left: 8,
                                  bottom: 8,
                                  right: 8,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.62),
                                      borderRadius: BorderRadius.circular(
                                        TvTheme.radiusPill,
                                      ),
                                    ),
                                    child: Text(
                                      item.newEpTitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isFocused
                                    ? Colors.white
                                    : Colors.white.withValues(alpha: 0.88),
                                fontSize: 14,
                                fontWeight: isFocused
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              item.progress.isNotEmpty
                                  ? item.progress
                                  : (item.totalCount.isNotEmpty
                                      ? '${item.totalCount} 话全'
                                      : '连载中'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isFocused
                                    ? Colors.white.withValues(alpha: 0.78)
                                    : TvTheme.tvTextSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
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
