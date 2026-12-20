import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/tv_ui/tv_ui.dart';
import '../../../player/presentation/tv_media_dispatcher.dart';
import '../../../../widgets/tv_status_view.dart';
import '../providers/user_content_provider.dart';
import 'tv_user_media_card.dart';

class TvBangumiTab extends ConsumerStatefulWidget {
  const TvBangumiTab({super.key});

  @override
  ConsumerState<TvBangumiTab> createState() => _TvBangumiTabState();
}

class _TvBangumiTabState extends ConsumerState<TvBangumiTab> {
  final TvLazyListState _gridState = TvLazyListState();

  @override
  void dispose() {
    _gridState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bangumiAsync = ref.watch(userBangumiProvider);

    return bangumiAsync.when(
      loading: () => const TvLoadingView(message: '正在拉取追番列表...'),
      error: (error, _) => TvErrorView(
        error: error.toString(),
        onRetry: () => ref.invalidate(userBangumiProvider),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const TvEmptyView(message: '暂无追番记录');
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            const crossAxisCount = 4;
            const spacing = 16.0;
            const horizontalPad = 12.0;
            final availableWidth =
                (constraints.maxWidth - horizontalPad - spacing * (crossAxisCount - 1))
                    .clamp(240.0, double.infinity);
            final cardWidth = availableWidth / crossAxisCount;
            final coverHeight = cardWidth * 4 / 3;
            const textHeight = 86.0;
            final childAspectRatio = cardWidth / (coverHeight + textHeight);

            return TvLazyVerticalGrid(
              state: _gridState,
              focusGroupKey: 'user.bangumi.grid',
              memoryKey: 'user.bangumi.grid',
              focusAlignment: TvLazyFocusAlignment.start,
              cacheExtent: 640,
              itemCount: items.length,
              crossAxisCount: crossAxisCount,
              childAspectRatio: childAspectRatio,
              crossAxisSpacing: spacing,
              mainAxisSpacing: 20.0,
              contentPadding: const EdgeInsets.fromLTRB(6, 12, 6, 28),
              itemBuilder: (context, index) {
                final item = items[index];
                final subtitle = item.progress.isNotEmpty
                    ? item.progress
                    : (item.totalCount.isNotEmpty
                          ? '${item.totalCount} 话全'
                          : '连载中');
                return TvUserMediaCard(
                  stableKey: 'user.bangumi.${item.seasonId}',
                  coverUrl: item.cover,
                  title: item.title,
                  subtitle: subtitle,
                  badgeText: item.newEpTitle.isNotEmpty
                      ? item.newEpTitle
                      : (item.badge.isNotEmpty ? item.badge : null),
                  aspectRatio: 3 / 4,
                  autofocus: false,
                  onClick: item.seasonId > 0
                      ? () {
                          TvMediaDispatcher.openPgc(context, item.seasonId);
                        }
                      : null,
                );
              },
            );
          },
        );
      },
    );
  }
}
