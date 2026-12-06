import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../models/user/user_history_model.dart';
import '../../../../router/route_paths.dart';
import '../../../../widgets/tv_image.dart';
import '../../../../widgets/tv_status_view.dart';
import '../providers/user_content_provider.dart';

/// A ten-foot viewing-history list.
///
/// One horizontal row exposes the cover, title, creator, progress and recency
/// together so D-pad navigation never has to enter a dense card grid.
class TvHistoryTab extends ConsumerStatefulWidget {
  const TvHistoryTab({super.key});

  @override
  ConsumerState<TvHistoryTab> createState() => _TvHistoryTabState();
}

class _TvHistoryTabState extends ConsumerState<TvHistoryTab> {
  final TvLazyListState _listState = TvLazyListState(estimatedItemExtent: 130);
  final Map<String, FocusNode> _focusNodes = {};

  FocusNode _focusNodeFor(UserHistoryItem item, int index) {
    final identity = item.bvid.isNotEmpty
        ? item.bvid
        : (item.seasonId > 0
              ? 'pgc_${item.seasonId}_${item.epId}'
              : 'history.$index');
    return _focusNodes.putIfAbsent(
      identity,
      () => FocusNode(debugLabel: 'HistoryRow_$identity'),
    );
  }

  @override
  void dispose() {
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    _listState.dispose();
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

        return _HistoryList(
          items: items,
          state: _listState,
          nodeForItem: _focusNodeFor,
          onSelect: (item) {
            if (item.business == 'pgc' && item.seasonId > 0) {
              context.push(RoutePaths.bangumiPlayerWithSeasonId(item.seasonId));
              return;
            }
            if (item.bvid.isEmpty) return;
            context.push(RoutePaths.playerWithBvid(item.bvid));
          },
        );
      },
    );
  }
}

class _HistoryList extends StatelessWidget {
  const _HistoryList({
    required this.items,
    required this.state,
    required this.nodeForItem,
    required this.onSelect,
  });

  final List<UserHistoryItem> items;
  final TvLazyListState state;
  final FocusNode Function(UserHistoryItem item, int index) nodeForItem;
  final ValueChanged<UserHistoryItem> onSelect;

  @override
  Widget build(BuildContext context) {
    return TvLazyColumn(
      state: state,
      focusGroupKey: 'user.history.list',
      memoryKey: 'user.history.list',
      itemCount: items.length,
      spacing: 10,
      contentPadding: const EdgeInsets.fromLTRB(6, 4, 6, 18),
      itemBuilder: (context, index) {
        final item = items[index];
        final progressRatio = item.duration > 0
            ? (item.progress / item.duration).clamp(0.0, 1.0)
            : 0.0;
        return _HistoryRow(
          key: ValueKey(
            item.bvid.isNotEmpty ? item.bvid : 'history.roster.$index',
          ),
          item: item,
          progress: progressRatio,
          focusNode: nodeForItem(item, index),
          autofocus: index == 0,
          onSelect: () => onSelect(item),
        );
      },
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    super.key,
    required this.item,
    required this.progress,
    required this.focusNode,
    required this.autofocus,
    required this.onSelect,
  });

  final UserHistoryItem item;
  final double progress;
  final FocusNode focusNode;
  final bool autofocus;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = TvMaterialTheme.of(context);
    final author = item.authorName.isNotEmpty
        ? item.authorName
        : 'Bilibili 创作者';
    final progressLabel = Formatters.formatProgress(
      item.progress,
      item.duration,
    );
    final viewedAtLabel = Formatters.formatDateTime(item.viewAt);
    final semanticsLabel = [
      item.title,
      author,
      progressLabel,
      if (viewedAtLabel.isNotEmpty) '最近观看 $viewedAtLabel',
    ].join('，');

    return TvMaterialInteractiveSurface(
      stableKey: 'user.history.${item.bvid}',
      focusNode: focusNode,
      autofocus: autofocus,
      onClick: onSelect,
      semanticLabel: semanticsLabel,
      padding: const EdgeInsets.all(7),
      style: TvCardDefaults.style(theme),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 188,
            child: _HistoryThumbnail(item: item, progress: progress),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: _HistoryCopy(
              title: item.title,
              author: author,
              progressLabel: progressLabel,
              viewedAtLabel: viewedAtLabel,
              progress: progress,
            ),
          ),
          const SizedBox(width: 18),
          const _HistoryAction(),
        ],
      ),
    );
  }
}

class _HistoryThumbnail extends StatelessWidget {
  const _HistoryThumbnail({required this.item, required this.progress});

  final UserHistoryItem item;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final theme = TvMaterialTheme.of(context);
    final tokens = TvDesignSystem.of(context);
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ClipRRect(
        borderRadius: theme.shapes.small,
        child: Stack(
          fit: StackFit.expand,
          children: [
            TvImage(imageUrl: item.cover, fit: BoxFit.cover),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      tokens.canvas.withValues(alpha: 0.70),
                    ],
                    stops: const [0.58, 1.0],
                  ),
                ),
              ),
            ),
            if (item.duration > 0)
              Positioned(
                right: 8,
                bottom: 7,
                child: Text(
                  Formatters.formatDuration(item.duration),
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SizedBox(
                height: 3,
                child: ColoredBox(
                  color: tokens.glassStrong,
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: progress,
                    child: DecoratedBox(
                      decoration: BoxDecoration(gradient: tokens.brandGlow),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryCopy extends StatelessWidget {
  const _HistoryCopy({
    required this.title,
    required this.author,
    required this.progressLabel,
    required this.viewedAtLabel,
    required this.progress,
  });

  final String title;
  final String author;
  final String progressLabel;
  final String viewedAtLabel;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final titleColor = TvInteractiveContent.color(
      context,
      idle: tokens.textPrimary,
      focused: tokens.canvas,
      selected: tokens.textPrimary,
    );
    final supportingColor = TvInteractiveContent.color(
      context,
      idle: tokens.textSecondary,
      focused: Color.alphaBlend(
        tokens.textMuted.withValues(alpha: 0.56),
        tokens.canvas,
      ),
      selected: tokens.textSecondary,
    );
    final statusColor = TvInteractiveContent.color(
      context,
      idle: tokens.accentCool,
      focused: tokens.canvas,
      selected: tokens.accentCool,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          title,
          maxLines: 2,
          style: TextStyle(
            color: titleColor,
            fontSize: 16,
            fontWeight: FontWeight.w700,
            height: 1.28,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                author,
                maxLines: 1,
                style: TextStyle(
                  color: supportingColor,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (viewedAtLabel.isNotEmpty) ...[
              const SizedBox(width: 12),
              Text(
                viewedAtLabel,
                style: TextStyle(color: supportingColor, fontSize: 11.5),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            if (progress > 0 && progress < 1)
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                ),
              ),
            if (progress > 0 && progress < 1) const SizedBox(width: 7),
            Text(
              progressLabel,
              style: TextStyle(
                color: statusColor,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _HistoryAction extends StatelessWidget {
  const _HistoryAction();

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final contentColor = TvInteractiveContent.color(
      context,
      idle: tokens.textSecondary,
      focused: tokens.canvas,
      selected: tokens.textSecondary,
    );
    return Align(
      alignment: Alignment.centerRight,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '继续观看',
            style: TextStyle(
              color: contentColor,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            Icons.play_circle_outline_rounded,
            color: contentColor,
            size: 24,
          ),
        ],
      ),
    );
  }
}
