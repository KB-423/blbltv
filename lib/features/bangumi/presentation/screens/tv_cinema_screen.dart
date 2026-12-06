import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../router/route_paths.dart';
import '../../../../widgets/tv_image.dart';
import '../../../../widgets/tv_scaffold.dart';
import '../../../../widgets/tv_status_view.dart';
import '../../../main/presentation/providers/nav_rail_focus_provider.dart';
import '../../data/models/bangumi_season_model.dart';
import '../providers/cinema_provider.dart';

/// TV 影视大厅（电影 / 电视剧 / 纪录片 / 综艺）
/// 采用纵向分类楼层 + 每层横向海报名单（Swimlane）大屏布局，无冗余大标题。
class TvCinemaScreen extends ConsumerStatefulWidget {
  const TvCinemaScreen({super.key});

  @override
  ConsumerState<TvCinemaScreen> createState() => _TvCinemaScreenState();
}

class _TvCinemaScreenState extends ConsumerState<TvCinemaScreen> {
  final TvLazyListState _verticalState = TvLazyListState();
  final Map<String, TvLazyListState> _rowStates = {};
  final TvFocusMemoryController _contentFocusMemory = TvFocusMemoryController(
    debugLabel: 'CinemaContentFocusMemory',
  );
  NavRailFocusService? _navFocusService;
  Object? _contentFocusRegistration;

  TvLazyListState _rowStateFor(String shelfId) {
    return _rowStates.putIfAbsent(shelfId, TvLazyListState.new);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final service = ref.read(navRailFocusServiceProvider);
        _navFocusService = service;
        _contentFocusRegistration = service.registerContentFocusCallback(
          _restoreContentFocus,
        );
      }
    });
  }

  @override
  void dispose() {
    final registration = _contentFocusRegistration;
    if (registration != null) {
      _navFocusService?.unregisterContentFocusCallback(registration);
    }
    _contentFocusMemory.dispose();
    _verticalState.dispose();
    for (final s in _rowStates.values) {
      s.dispose();
    }
    super.dispose();
  }

  bool _restoreContentFocus() {
    return _contentFocusMemory.restore();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(cinemaProvider);
    final notifier = ref.read(cinemaProvider.notifier);

    return TvFocusMemoryBoundary(
      controller: _contentFocusMemory,
      child: TvFocusGroup(
        id: TvFocusId.regionCinemaShelf,
        memoryKey: 'region.cinema.shelf',
        enter: TvEnterBehavior.restore,
        child: TvScaffold(
          header: TvTabRow(
            stableKey: 'cinema.tabs',
            tabs: [
              for (final tab in CinemaTab.values) TvTabData(label: tab.label),
            ],
            selectedIndex: CinemaTab.values.indexOf(state.activeTab),
            spacing: 12,
            onTabSelected: (index) {
              notifier.selectTab(CinemaTab.values[index]);
              ref.read(topBarDisplayModeProvider.notifier).showFull();
            },
          ),
          body: _buildBody(state, notifier),
        ),
      ),
    );
  }

  Widget _buildBody(CinemaState state, CinemaNotifier notifier) {
    if (state.isLoading && state.shelves.isEmpty) {
      return TvLoadingView(message: '正在加载${state.activeTab.label}...');
    }

    if (state.error != null && state.shelves.isEmpty) {
      return TvErrorView(
        error: state.error!,
        onRetry: notifier.refresh,
      );
    }

    if (state.shelves.isEmpty) {
      return TvEmptyView(
        message: '暂无${state.activeTab.label}片单',
        onRefresh: notifier.refresh,
      );
    }

    return TvLazyColumn(
      state: _verticalState,
      itemCount: state.shelves.length,
      spacing: 24,
      contentPadding: const EdgeInsets.only(bottom: 36),
      focusGroupKey: 'cinema.shelves',
      memoryKey: 'cinema.shelves',
      focusAlignment: TvLazyFocusAlignment.pivot,
      pivotFraction: 0.28,
      itemBuilder: (context, shelfIndex) {
        final shelf = state.shelves[shelfIndex];
        return _CinemaShelfRow(
          shelf: shelf,
          rowState: _rowStateFor(shelf.id),
          onFocusInRow: () {
            if (shelfIndex > 0) {
              ref.read(topBarDisplayModeProvider.notifier).showCompact();
            } else {
              ref.read(topBarDisplayModeProvider.notifier).showFull();
            }
          },
          onSelectSeason: (season) {
            context.push(
              RoutePaths.bangumiPlayerWithSeasonId(season.seasonId),
            );
          },
        );
      },
    );
  }
}

class _CinemaShelfRow extends StatelessWidget {
  const _CinemaShelfRow({
    required this.shelf,
    required this.rowState,
    required this.onFocusInRow,
    required this.onSelectSeason,
  });

  final CinemaShelf shelf;
  final TvLazyListState rowState;
  final VoidCallback onFocusInRow;
  final ValueChanged<BangumiSeasonModel> onSelectSeason;

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 12),
          child: Text(
            shelf.title,
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
        ),
        TvFocusGroup(
          horizontalEdge: TvEdgeBehavior.stop,
          verticalEdge: TvEdgeBehavior.leave,
          child: SizedBox(
            height: 284,
            child: TvLazyRow(
              state: rowState,
              focusGroupKey: 'cinema.row.${shelf.id}',
              memoryKey: 'cinema.row.${shelf.id}',
              itemCount: shelf.items.length,
              spacing: 16,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 8,
              ),
              focusAlignment: TvLazyFocusAlignment.pivot,
              pivotFraction: 0.22,
              itemBuilder: (context, index) {
                final season = shelf.items[index];
                return _CinemaPosterCard(
                  shelfId: shelf.id,
                  season: season,
                  onFocusChange: (focused) {
                    if (focused) onFocusInRow();
                  },
                  onSelect: () => onSelectSeason(season),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _CinemaPosterCard extends StatelessWidget {
  const _CinemaPosterCard({
    required this.shelfId,
    required this.season,
    required this.onFocusChange,
    required this.onSelect,
  });

  final String shelfId;
  final BangumiSeasonModel season;
  final ValueChanged<bool> onFocusChange;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return TvClickableSurface(
      stableKey: 'cinema.$shelfId.${season.seasonId}',
      onFocusChange: onFocusChange,
      onClick: onSelect,
      semanticLabel: season.title,
      child: SizedBox(
        width: 166,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: tokens.cardRadius,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    TvImage(imageUrl: season.cover, fit: BoxFit.cover),
                    if (season.badge.isNotEmpty)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: tokens.accent,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            season.badge,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    if (season.score.isNotEmpty)
                      Positioned(
                        left: 8,
                        bottom: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.74),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            season.score,
                            style: TextStyle(
                              color: tokens.warning,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                season.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (season.indexShow.isNotEmpty) ...[
              const SizedBox(height: 2),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
                child: Builder(
                  builder: (context) {
                    final baseColor =
                        DefaultTextStyle.of(context).style.color ??
                        tokens.textMuted;
                    return Text(
                      season.indexShow,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: baseColor.withValues(alpha: 0.68),
                        fontSize: 11.5,
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
