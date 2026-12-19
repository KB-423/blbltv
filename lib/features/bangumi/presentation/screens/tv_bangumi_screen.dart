import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../core/theme/tv_design_system.dart';
import '../../../player/presentation/tv_media_dispatcher.dart';
import '../../../../widgets/tv_image.dart';
import '../../../../widgets/tv_scaffold.dart';
import '../../../../widgets/tv_status_view.dart';
import '../../../main/presentation/providers/nav_rail_focus_provider.dart';
import '../../../main/presentation/providers/shell_background_provider.dart';
import '../../data/models/bangumi_season_model.dart';
import '../providers/bangumi_provider.dart';

/// TV 追番 / 影视专区屏幕 (全量真实官方接口，零Mock)
class TvBangumiScreen extends ConsumerStatefulWidget {
  const TvBangumiScreen({super.key});

  @override
  ConsumerState<TvBangumiScreen> createState() => _TvBangumiScreenState();
}

class _TvBangumiScreenState extends ConsumerState<TvBangumiScreen> {
  final ScrollController _scrollController = ScrollController();
  late final TvLazyListState _gridListState = TvLazyListState(
    controller: _scrollController,
    ownsController: false,
  );
  final FocusNode _firstCardFocusNode = FocusNode(debugLabel: 'BangumiFirstCardFocus');
  final TvFocusMemoryController _contentFocusMemory = TvFocusMemoryController(
    debugLabel: 'BangumiContentFocusMemory',
  );
  NavRailFocusService? _navFocusService;
  Object? _contentFocusRegistration;
  bool _hasUpdatedBackdrop = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final service = ref.read(navRailFocusServiceProvider);
      _navFocusService = service;
      _contentFocusRegistration = service.registerContentFocusCallback(_restoreContentFocus);
      _updateInitialBackdrop();
    });
  }

  void _updateInitialBackdrop() {
    if (!_hasUpdatedBackdrop && mounted) {
      final seasons = ref.read(bangumiFeedProvider).seasons;
      if (seasons.isNotEmpty) {
        _hasUpdatedBackdrop = true;
        ref.read(shellBackgroundProvider.notifier).showImage(seasons[0].cover);
      }
    }
  }

  bool _restoreContentFocus() {
    if (_contentFocusMemory.restore()) return true;
    if (_firstCardFocusNode.canRequestFocus) {
      _firstCardFocusNode.requestFocus();
      return true;
    }
    return TvFocusCoordinator.instance.focusTo(TvFocusId.regionBangumiGrid);
  }

  @override
  void dispose() {
    final registration = _contentFocusRegistration;
    if (registration != null) {
      _navFocusService?.unregisterContentFocusCallback(registration);
    }
    _contentFocusMemory.dispose();
    _gridListState.dispose();
    _scrollController.dispose();
    _firstCardFocusNode.dispose();
    try {
      ref.read(topBarDisplayModeProvider.notifier).showFull();
      ref.read(shellBackgroundProvider.notifier).showDefaultDark();
    } on StateError catch (e) {
      debugPrint('[TvBangumiScreen] dispose 时容器已销毁: $e');
    }
    super.dispose();
  }

  void _scrollToTop() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(bangumiFeedProvider, (previous, next) {
      if (!_hasUpdatedBackdrop && next.seasons.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _updateInitialBackdrop();
        });
      }
    });

    final feedState = ref.watch(bangumiFeedProvider);

    return TvFocusMemoryBoundary(
      controller: _contentFocusMemory,
      child: TvScaffold(
        header: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TvFocusGroup(
            horizontalEdge: TvEdgeBehavior.stop,
            verticalEdge: TvEdgeBehavior.leave,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TvButton(
                  stableKey: 'bangumi.refresh',
                  variant: TvButtonVariant.text,
                  onDirection: (direction) {
                    if (direction == TraversalDirection.left ||
                        direction == TraversalDirection.up) {
                      return TvFocusCoordinator.instance.focusTo(TvFocusId.navBangumi);
                    }
                    return false;
                  },
                  onClick: () => ref.read(bangumiFeedProvider.notifier).refresh(),
                  leading: feedState.isRefreshing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded, size: 17),
                  child: Text(feedState.isRefreshing ? '正在刷新...' : '刷新'),
                ),
                const SizedBox(width: 8),
                TvButton(
                  stableKey: 'bangumi.scrollTop',
                  variant: TvButtonVariant.text,
                  onClick: _scrollToTop,
                  onDirection: (direction) {
                    if (direction == TraversalDirection.up) {
                      return TvFocusCoordinator.instance.focusTo(TvFocusId.navBangumi);
                    }
                    return false;
                  },
                  leading: const Icon(Icons.vertical_align_top_rounded, size: 17),
                  child: const Text('顶部'),
                ),
              ],
            ),
          ),
        ),
        body: _buildBody(feedState),
      ),
    );
  }

  Widget _buildBody(BangumiState feedState) {
    if (feedState.isLoading && feedState.seasons.isEmpty) {
      return const TvLoadingView(message: '正在获取新番与影视列表...');
    }

    if (feedState.error != null && feedState.seasons.isEmpty) {
      return TvErrorView(
        error: feedState.error!,
        onRetry: () => ref.read(bangumiFeedProvider.notifier).refresh(),
      );
    }

    final seasons = feedState.seasons;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final bool isShortViewport = constraints.maxHeight < 650;
        const double spacing = 16.0;

        int crossAxisCount = 5;
        if (width < 900) {
          crossAxisCount = isShortViewport ? 5 : 3;
        } else if (width < 1250) {
          crossAxisCount = isShortViewport ? 5 : 4;
        }

        final double totalHorizontalPadding = spacing * (crossAxisCount - 1);
        final double cardWidth = (width - totalHorizontalPadding) / crossAxisCount;
        final double coverHeight = cardWidth * 4 / 3;
        final double textHeight = 82.0;
        final double cardHeight = coverHeight + textHeight;
        final double childAspectRatio = cardWidth / cardHeight;

        return NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification is ScrollEndNotification) {
              if (notification.metrics.extentAfter < 500) {
                ref.read(bangumiFeedProvider.notifier).loadMore();
              }
            }
            return false;
          },
          child: TvFocusGroup(
            id: TvFocusId.regionBangumiGrid,
            memoryKey: 'region.bangumi.grid',
            enter: TvEnterBehavior.restore,
            child: TvLazyVerticalGrid(
              state: _gridListState,
              focusGroupKey: 'bangumi.grid',
              memoryKey: 'region.bangumi.grid',
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: spacing,
              mainAxisSpacing: spacing,
              childAspectRatio: childAspectRatio,
              cacheExtent: 720,
              contentPadding: const EdgeInsets.fromLTRB(6, 6, 6, 40),
              itemCount: seasons.length + (feedState.isLoadingMore ? crossAxisCount : 0),
              itemBuilder: (context, index) {
                if (index >= seasons.length) {
                  final tokens = TvDesignSystem.of(context);
                  return Container(
                    decoration: BoxDecoration(color: tokens.glass, borderRadius: tokens.cardRadius),
                    child: Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(tokens.textMuted),
                        ),
                      ),
                    ),
                  );
                }

                final season = seasons[index];
                final isFirstCard = index == 0;
                final isLeftCol = (index % crossAxisCount) == 0;
                final isTopRow = index < crossAxisCount;
                final isLastRow = index >= (seasons.length - crossAxisCount);

                return _TvBangumiCard(
                  season: season,
                  autofocus: false,
                  focusNode: isFirstCard ? _firstCardFocusNode : null,
                  onDirection: (direction) {
                    if (isTopRow && direction == TraversalDirection.up) {
                      ref.read(topBarDisplayModeProvider.notifier).showFull();
                      return TvFocusCoordinator.instance.focusTo(TvFocusId.navBangumi);
                    }
                    if (isLeftCol && direction == TraversalDirection.left) {
                      return TvFocusCoordinator.instance.focusTo(TvFocusId.navBangumi);
                    }
                    return false;
                  },
                  onFocusChange: (focused) {
                    if (focused) {
                      ref.read(shellBackgroundProvider.notifier).showImage(season.cover);
                      if (index >= crossAxisCount) {
                        ref.read(topBarDisplayModeProvider.notifier).showCompact();
                      } else {
                        ref.read(topBarDisplayModeProvider.notifier).showFull();
                      }
                      if (isLastRow) {
                        ref.read(bangumiFeedProvider.notifier).loadMore();
                      }
                    }
                  },
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _TvBangumiCard extends ConsumerWidget {
  final BangumiSeasonModel season;
  final bool autofocus;
  final FocusNode? focusNode;
  final TvDirectionCallback? onDirection;
  final ValueChanged<bool>? onFocusChange;

  const _TvBangumiCard({
    required this.season,
    this.autofocus = false,
    this.focusNode,
    this.onDirection,
    this.onFocusChange,
  });

  void _handlePlayBangumi(BuildContext context, WidgetRef ref) {
    TvMediaDispatcher.openPgc(context, season.seasonId);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = TvMaterialTheme.of(context);
    final tokens = TvDesignSystem.of(context);
    return TvMaterialInteractiveSurface(
      stableKey: 'bangumi.card.${season.seasonId}',
      focusNode: focusNode,
      autofocus: autofocus,
      isEntry: autofocus,
      onClick: () => _handlePlayBangumi(context, ref),
      onDirection: onDirection,
      onFocusChange: onFocusChange,
      semanticLabel: season.title,
      style: TvCardDefaults.style(theme),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 竖版纯净无边框影院海报图
          AspectRatio(
            aspectRatio: 3 / 4,
            child: Container(
              decoration: BoxDecoration(borderRadius: theme.shapes.large),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  TvNetworkImage(imageUrl: season.cover),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, tokens.canvas.withValues(alpha: 0.82)],
                          stops: const [0.58, 1.0],
                        ),
                      ),
                    ),
                  ),
                  if (season.score.isNotEmpty)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: tokens.canvas.withValues(alpha: 0.82),
                          borderRadius: tokens.pillRadius,
                          border: Border.all(color: tokens.hairline),
                        ),
                        child: Text(
                          '${season.score}分',
                          style: TextStyle(
                            color: tokens.warning,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: 8,
                    child: Text(
                      season.indexShow.isNotEmpty ? season.indexShow : season.order,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tokens.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          // 下方无边框标题
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Builder(
                builder: (context) {
                  final titleColor = TvInteractiveContent.color(
                    context,
                    idle: tokens.textPrimary,
                    focused: tokens.canvas,
                    selected: tokens.textPrimary,
                  );
                  return Text(
                    season.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: titleColor,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      height: 1.28,
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
