import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../models/user/user_history_model.dart';
import '../../../player/presentation/tv_media_dispatcher.dart';
import '../../../../widgets/tv_image.dart';
import '../../../../widgets/tv_status_view.dart';
import '../../data/repositories/user_repository.dart';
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
  final List<UserHistoryItem> _extraItems = [];
  bool _isLoadingMore = false;
  bool _hasMore = true;
  int _nextMax = 0;
  int _nextViewAt = 0;

  static String _identityFor(UserHistoryItem item, int index) {
    final base = item.bvid.isNotEmpty
        ? item.bvid
        : (item.seasonId > 0 ? 'pgc_${item.seasonId}_${item.epId}' : 'row_$index');
    return '${base}_${item.viewAt}_$index';
  }

  FocusNode _focusNodeFor(UserHistoryItem item, int index) {
    final identity = _identityFor(item, index);
    return _focusNodes.putIfAbsent(identity, () => FocusNode(debugLabel: 'HistoryRow_$identity'));
  }

  Future<void> _loadMore(List<UserHistoryItem> baseItems) async {
    if (_isLoadingMore || !_hasMore) return;
    final allItems = [...baseItems, ..._extraItems];
    if (allItems.isEmpty) return;
    final viewAt = _nextViewAt > 0 ? _nextViewAt : allItems.last.viewAt;
    if (viewAt <= 0) {
      _hasMore = false;
      return;
    }
    setState(() => _isLoadingMore = true);
    try {
      final repo = ref.read(userRepositoryProvider);
      final page = await repo.fetchHistoryPage(max: _nextMax, viewAt: viewAt);
      if (!mounted) return;
      final existingKeys = {
        for (final item in allItems)
          '${item.bvid}_${item.seasonId}_${item.epId}_${item.viewAt}',
      };
      final appended = page.items.where((item) {
        final key = '${item.bvid}_${item.seasonId}_${item.epId}_${item.viewAt}';
        return existingKeys.add(key);
      }).toList();
      setState(() {
        _extraItems.addAll(appended);
        _nextMax = page.nextMax;
        _nextViewAt = page.nextViewAt;
        _hasMore = page.hasMore && appended.isNotEmpty;
        _isLoadingMore = false;
      });
    } catch (e) {
      debugPrint('[TvHistoryTab] 加载更多观看历史失败: $e');
      if (mounted) {
        setState(() {
          _isLoadingMore = false;
          _hasMore = false;
        });
      }
    }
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
      error: (error, _) =>
          TvErrorView(error: error.toString(), onRetry: () => ref.invalidate(userHistoryProvider)),
      data: (items) {
        if (items.isEmpty) {
          return const TvEmptyView(message: '暂无观看历史记录');
        }
        final combinedItems = _extraItems.isEmpty ? items : [...items, ..._extraItems];

        return _HistoryList(
          items: combinedItems,
          state: _listState,
          identityForItem: _identityFor,
          nodeForItem: _focusNodeFor,
          onNearEnd: () => _loadMore(items),
          onSelect: (item) {
            TvMediaDispatcher.open<void>(
              context,
              bvid: item.bvid,
              seasonId: item.business == 'pgc' ? item.seasonId : 0,
              isPgc: item.business == 'pgc',
            );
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
    required this.identityForItem,
    required this.nodeForItem,
    required this.onNearEnd,
    required this.onSelect,
  });

  final List<UserHistoryItem> items;
  final TvLazyListState state;
  final String Function(UserHistoryItem item, int index) identityForItem;
  final FocusNode Function(UserHistoryItem item, int index) nodeForItem;
  final VoidCallback onNearEnd;
  final ValueChanged<UserHistoryItem> onSelect;

  @override
  Widget build(BuildContext context) {
    return TvLazyColumn(
      state: state,
      focusGroupKey: 'user.history.list',
      memoryKey: 'user.history.list',
      focusAlignment: TvLazyFocusAlignment.start,
      cacheExtent: 640,
      itemCount: items.length,
      spacing: 22,
      contentPadding: const EdgeInsets.fromLTRB(6, 10, 6, 24),
      itemBuilder: (context, index) {
        final item = items[index];
        final identity = identityForItem(item, index);
        final progressRatio = item.duration > 0
            ? (item.progress / item.duration).clamp(0.0, 1.0)
            : 0.0;
        return _HistoryRow(
          key: ValueKey('history.$identity'),
          stableKey: 'user.history.$identity',
          item: item,
          progress: progressRatio,
          focusNode: nodeForItem(item, index),
          autofocus: false,
          onFocused: () {
            if (index >= items.length - 5) {
              onNearEnd();
            }
          },
          onSelect: () => onSelect(item),
        );
      },
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    super.key,
    required this.stableKey,
    required this.item,
    required this.progress,
    required this.focusNode,
    required this.autofocus,
    required this.onFocused,
    required this.onSelect,
  });

  final String stableKey;
  final UserHistoryItem item;
  final double progress;
  final FocusNode focusNode;
  final bool autofocus;
  final VoidCallback onFocused;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = TvMaterialTheme.of(context);
    final author = item.authorName.isNotEmpty ? item.authorName : 'Bilibili 创作者';
    final progressLabel = Formatters.formatProgress(item.progress, item.duration);
    final viewedAtLabel = Formatters.formatDateTime(item.viewAt);
    final semanticsLabel = [
      item.title,
      author,
      progressLabel,
      if (viewedAtLabel.isNotEmpty) '最近观看 $viewedAtLabel',
    ].join('，');

    return TvMaterialInteractiveSurface(
      stableKey: stableKey,
      focusNode: focusNode,
      autofocus: autofocus,
      onFocusChange: (focused) {
        if (focused) onFocused();
      },
      onClick: onSelect,
      semanticLabel: semanticsLabel,
      padding: const EdgeInsets.all(7),
      style: TvCardDefaults.style(theme, focusScale: 1.015),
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
                    colors: [Colors.transparent, tokens.canvas.withValues(alpha: 0.70)],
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
                    child: DecoratedBox(decoration: BoxDecoration(gradient: tokens.brandGlow)),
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
      focused: Color.alphaBlend(tokens.textMuted.withValues(alpha: 0.56), tokens.canvas),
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
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: titleColor,
            fontSize: 16,
            fontWeight: FontWeight.w700,
            height: 1.32,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                author,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: supportingColor,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (viewedAtLabel.isNotEmpty) ...[
              const SizedBox(width: 12),
              Text(viewedAtLabel, style: TextStyle(color: supportingColor, fontSize: 11.5)),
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
                decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle),
              ),
            if (progress > 0 && progress < 1) const SizedBox(width: 7),
            Text(
              progressLabel,
              style: TextStyle(color: statusColor, fontSize: 12, fontWeight: FontWeight.w700),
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
            style: TextStyle(color: contentColor, fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: 8),
          Icon(Icons.play_circle_outline_rounded, color: contentColor, size: 24),
        ],
      ),
    );
  }
}
