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

/// TV 我的收藏选项卡（Cinema Liquid Glass v2 液态玻璃侧栏 + 无边框 3 列大剧照网格）
class TvFavoritesTab extends ConsumerStatefulWidget {
  const TvFavoritesTab({super.key});

  @override
  ConsumerState<TvFavoritesTab> createState() => _TvFavoritesTabState();
}

class _TvFavoritesTabState extends ConsumerState<TvFavoritesTab> {
  int? _selectedMediaId;

  @override
  Widget build(BuildContext context) {
    final foldersAsync = ref.watch(userFavFoldersProvider);

    return foldersAsync.when(
      loading: () => const TvLoadingView(message: '正在拉取收藏夹...'),
      error: (err, _) => TvErrorView(
        error: err.toString(),
        onRetry: () => ref.invalidate(userFavFoldersProvider),
      ),
      data: (folders) {
        if (folders.isEmpty) {
          return const TvEmptyView(message: '暂无收藏夹');
        }

        final currentId = _selectedMediaId ?? folders.first.id;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 左侧：收藏夹液态玻璃列表
            SizedBox(
              width: 230,
              child: ListView.builder(
                padding: const EdgeInsets.only(top: 14, right: 20, bottom: 16),
                itemCount: folders.length,
                itemBuilder: (context, index) {
                  final folder = folders[index];
                  final isSelected = folder.id == currentId;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TvFocusable(
                      autofocus: index == 0,
                      enableEffects: false,
                      onSelect: () {
                        setState(() {
                          _selectedMediaId = folder.id;
                        });
                      },
                      builder: (context, isFocused, child) {
                        return AnimatedScale(
                          scale: isFocused ? 1.04 : 1.0,
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutCubic,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOutCubic,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            decoration: TvTheme.cinemaGlassPanelDecoration(
                              isFocused: isFocused,
                              isSelected: isSelected,
                              radius: TvTheme.radiusTile,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  folder.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: isFocused || isSelected
                                        ? Colors.white
                                        : TvTheme.tvTextPrimary,
                                    fontSize: 14,
                                    fontWeight: (isSelected || isFocused)
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${folder.mediaCount} 个视频',
                                  style: TextStyle(
                                    color: isFocused
                                        ? Colors.white70
                                        : TvTheme.tvTextSecondary,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                      child: const SizedBox.shrink(),
                    ),
                  );
                },
              ),
            ),

            // 右侧：当前收藏夹无边框大剧照内容网格
            Expanded(
              child: _buildFolderContent(currentId),
            ),
          ],
        );
      },
    );
  }

  Widget _buildFolderContent(int mediaId) {
    final resourcesAsync = ref.watch(userFavResourcesProvider(mediaId));

    return resourcesAsync.when(
      loading: () => const TvLoadingView(message: '正在拉取收藏内容...'),
      error: (err, _) => TvErrorView(
        error: err.toString(),
        onRetry: () => ref.invalidate(userFavResourcesProvider(mediaId)),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const TvEmptyView(message: '该收藏夹暂无视频');
        }

        return GridView.builder(
          cacheExtent: 720,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            childAspectRatio: 1.22,
            crossAxisSpacing: 22,
            mainAxisSpacing: 20,
          ),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];

            return TvFocusable(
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
                              if (item.duration > 0)
                                Positioned(
                                  right: 10,
                                  bottom: 8,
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
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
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
                              Text(
                                item.upperName.isNotEmpty
                                    ? item.upperName
                                    : 'Bilibili 创作者',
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
