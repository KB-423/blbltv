import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../router/route_paths.dart';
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

        return TvLazyVerticalGrid(
          state: _gridState,
          focusGroupKey: 'user.bangumi.grid',
          memoryKey: 'user.bangumi.grid',
          itemCount: items.length,
          crossAxisCount: 4,
          childAspectRatio: 0.65,
          crossAxisSpacing: 24,
          mainAxisSpacing: 22,
          contentPadding: const EdgeInsets.symmetric(
            vertical: 14,
            horizontal: 6,
          ),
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
              autofocus: index == 0,
              onClick: item.seasonId > 0
                  ? () {
                      context.push(
                        RoutePaths.bangumiPlayerWithSeasonId(item.seasonId),
                      );
                    }
                  : null,
            );
          },
        );
      },
    );
  }
}
