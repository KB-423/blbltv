import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../router/route_paths.dart';
import '../../../../widgets/tv_status_view.dart';
import '../providers/user_content_provider.dart';
import 'tv_user_media_card.dart';

class TvHistoryTab extends ConsumerStatefulWidget {
  const TvHistoryTab({super.key});

  @override
  ConsumerState<TvHistoryTab> createState() => _TvHistoryTabState();
}

class _TvHistoryTabState extends ConsumerState<TvHistoryTab> {
  final TvLazyListState _gridState = TvLazyListState();

  @override
  void dispose() {
    _gridState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final historyAsync = ref.watch(userHistoryProvider);

    return historyAsync.when(
      loading: () => const TvLoadingView(message: '正在加载观看历史...'),
      error: (error, _) => TvErrorView(
        error: error.toString(),
        onRetry: () => ref.invalidate(userHistoryProvider),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const TvEmptyView(message: '暂无观看历史记录');
        }

        return TvLazyVerticalGrid(
          state: _gridState,
          focusGroupKey: 'user.history.grid',
          memoryKey: 'user.history.grid',
          itemCount: items.length,
          crossAxisCount: 3,
          childAspectRatio: 1.24,
          crossAxisSpacing: 26,
          mainAxisSpacing: 22,
          contentPadding: const EdgeInsets.symmetric(
            vertical: 14,
            horizontal: 6,
          ),
          itemBuilder: (context, index) {
            final item = items[index];
            final progressRatio = item.duration > 0
                ? item.progress / item.duration
                : 0.0;
            return TvUserMediaCard(
              stableKey: 'user.history.${item.bvid}',
              coverUrl: item.cover,
              title: item.title,
              subtitle:
                  '${item.authorName.isNotEmpty ? item.authorName : 'Bilibili UP主'} · ${Formatters.formatProgress(item.progress, item.duration)}',
              durationSeconds: item.duration,
              progress: progressRatio,
              autofocus: index == 0,
              onClick: () {
                context.push(RoutePaths.playerWithBvid(item.bvid));
              },
            );
          },
        );
      },
    );
  }
}
