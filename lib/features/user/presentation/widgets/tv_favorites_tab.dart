import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../player/presentation/tv_media_dispatcher.dart';
import '../../../../widgets/tv_status_view.dart';
import '../providers/user_content_provider.dart';
import 'tv_user_media_card.dart';

class TvFavoritesTab extends ConsumerStatefulWidget {
  const TvFavoritesTab({super.key});

  @override
  ConsumerState<TvFavoritesTab> createState() => _TvFavoritesTabState();
}

class _TvFavoritesTabState extends ConsumerState<TvFavoritesTab> {
  final TvLazyListState _folderListState = TvLazyListState();
  final TvLazyListState _contentGridState = TvLazyListState();
  int? _selectedMediaId;

  @override
  void dispose() {
    _folderListState.dispose();
    _contentGridState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final foldersAsync = ref.watch(userFavFoldersProvider);

    return foldersAsync.when(
      loading: () => const TvLoadingView(message: '正在拉取收藏夹...'),
      error: (error, _) => TvErrorView(
        error: error.toString(),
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
            SizedBox(
              width: 230,
              child: TvLazyColumn(
                state: _folderListState,
                focusGroupKey: 'user.favorites.folders',
                memoryKey: 'user.favorites.folders',
                focusAlignment: TvLazyFocusAlignment.start,
                horizontalEdge: TvEdgeBehavior.leave,
                itemCount: folders.length,
                spacing: 12,
                contentPadding: const EdgeInsets.only(
                  top: 10,
                  right: 20,
                  bottom: 20,
                ),
                itemBuilder: (context, index) {
                  final folder = folders[index];
                  return TvSelectableSurface(
                    stableKey: 'user.favorites.folder.${folder.id}',
                    selected: folder.id == currentId,
                    autofocus: false,
                    onDirection: (direction) {
                      if (direction == TraversalDirection.right) {
                        return TvFocusRuntime.current?.focusGroupByKey(
                              'user.favorites.content',
                              direction: TraversalDirection.right,
                            ) ??
                            false;
                      }
                      return false;
                    },
                    onSelect: () {
                      setState(() {
                        _selectedMediaId = folder.id;
                      });
                    },
                    semanticLabel: folder.title,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            folder.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${folder.mediaCount} 个视频',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Expanded(child: _buildFolderContent(currentId)),
          ],
        );
      },
    );
  }

  Widget _buildFolderContent(int mediaId) {
    final resourcesAsync = ref.watch(userFavResourcesProvider(mediaId));

    return resourcesAsync.when(
      loading: () => const TvLoadingView(message: '正在拉取收藏内容...'),
      error: (error, _) => TvErrorView(
        error: error.toString(),
        onRetry: () => ref.invalidate(userFavResourcesProvider(mediaId)),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const TvEmptyView(message: '该收藏夹暂无视频');
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            const crossAxisCount = 3;
            const spacing = 16.0;
            const horizontalPad = 12.0;
            final availableWidth =
                (constraints.maxWidth - horizontalPad - spacing * (crossAxisCount - 1))
                    .clamp(240.0, double.infinity);
            final cardWidth = availableWidth / crossAxisCount;
            final coverHeight = cardWidth * 9 / 16;
            const textHeight = 86.0;
            final childAspectRatio = cardWidth / (coverHeight + textHeight);

            return TvLazyVerticalGrid(
              state: _contentGridState,
              focusGroupKey: 'user.favorites.content',
              memoryKey: 'user.favorites.content',
              focusAlignment: TvLazyFocusAlignment.start,
              cacheExtent: 640,
              horizontalEdge: TvEdgeBehavior.leave,
              itemCount: items.length,
              crossAxisCount: crossAxisCount,
              childAspectRatio: childAspectRatio,
              crossAxisSpacing: spacing,
              mainAxisSpacing: 20.0,
              contentPadding: const EdgeInsets.fromLTRB(6, 12, 6, 28),
              itemBuilder: (context, index) {
                final item = items[index];
                return TvUserMediaCard(
                  stableKey: 'user.favorite.${item.bvid}',
                  coverUrl: item.cover,
                  title: item.title,
                  subtitle: item.upperName.isNotEmpty
                      ? item.upperName
                      : 'Bilibili 创作者',
                  durationSeconds: item.duration,
                  onClick: () {
                    TvMediaDispatcher.openUgc(context, item.bvid);
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}
