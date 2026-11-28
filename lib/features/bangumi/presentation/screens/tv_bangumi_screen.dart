import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/theme/tv_theme.dart';
import '../../../../router/route_paths.dart';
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
  final FocusNode _firstCardFocusNode =
      FocusNode(debugLabel: 'BangumiFirstCardFocus');
  bool _hasInitialFocused = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _tryInitialFocus();
    });
  }

  void _tryInitialFocus() {
    if (!_hasInitialFocused && mounted) {
      final seasons = ref.read(bangumiFeedProvider).seasons;
      if (seasons.isNotEmpty) {
        ref.read(shellBackgroundProvider.notifier).showImage(seasons[0].cover);
      }
      if (seasons.isNotEmpty && _firstCardFocusNode.canRequestFocus) {
        _hasInitialFocused = true;
        _firstCardFocusNode.requestFocus();
      }
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _firstCardFocusNode.dispose();
    try {
      ref.read(topBarDisplayModeProvider.notifier).showFull();
      ref.read(shellBackgroundProvider.notifier).showDefaultDark();
    } catch (_) {}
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
      if (!_hasInitialFocused && next.seasons.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _tryInitialFocus();
        });
      }
    });

    final feedState = ref.watch(bangumiFeedProvider);

    return TvScaffold(
      header: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '追番 / 影视',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          TvFocusGroup(
            horizontalEdge: TvEdgeBehavior.stop,
            verticalEdge: TvEdgeBehavior.leave,
            child: Row(
              children: [
                TvFocusable(
                  enableEffects: false,
                  onDirection: (direction) {
                    if (direction == TraversalDirection.left) {
                      return TvFocusCoordinator.instance
                          .focusTo(TvFocusId.navBangumi);
                    }
                    return false;
                  },
                  onSelect: () =>
                      ref.read(bangumiFeedProvider.notifier).refresh(),
                  builder: (context, isFocused, child) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: isFocused
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isFocused ? Colors.white : Colors.white12,
                          width: 1.2,
                        ),
                        boxShadow: isFocused
                            ? [
                                BoxShadow(
                                  color: Colors.white.withValues(alpha: 0.28),
                                  blurRadius: 14,
                                  spreadRadius: 1,
                                ),
                              ]
                            : null,
                      ),
                      child: Row(
                        children: [
                          if (feedState.isRefreshing)
                            const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                    Colors.black),
                              ),
                            )
                          else
                            Icon(
                              Icons.refresh_rounded,
                              size: 17,
                              color: isFocused ? Colors.black : Colors.white,
                            ),
                          const SizedBox(width: 6),
                          Text(
                            feedState.isRefreshing ? '正在刷新...' : '刷新',
                            style: TextStyle(
                              color: isFocused ? Colors.black : Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                  child: const SizedBox.shrink(),
                ),
                const SizedBox(width: 12),
                TvFocusable(
                  enableEffects: false,
                  onSelect: _scrollToTop,
                  builder: (context, isFocused, child) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: isFocused
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isFocused ? Colors.white : Colors.white12,
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.vertical_align_top_rounded,
                            size: 17,
                            color: isFocused
                                ? Colors.black
                                : TvTheme.tvTextSecondary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '顶部',
                            style: TextStyle(
                              color: isFocused
                                  ? Colors.black
                                  : TvTheme.tvTextSecondary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                  child: const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ],
      ),
      body: _buildBody(feedState),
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
        const double spacing = 16.0;

        int crossAxisCount = 5;
        if (width < 900) {
          crossAxisCount = 3;
        } else if (width < 1250) {
          crossAxisCount = 4;
        }

        final double totalHorizontalPadding = spacing * (crossAxisCount - 1);
        final double cardWidth =
            (width - totalHorizontalPadding) / crossAxisCount;
        final double coverHeight = cardWidth * 4 / 3;
        final double textHeight = 64.0;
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
            child: GridView.builder(
              controller: _scrollController,
              cacheExtent: 720,
              padding: const EdgeInsets.only(bottom: 40),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: spacing,
                mainAxisSpacing: spacing,
                childAspectRatio: childAspectRatio,
              ),
              itemCount: seasons.length +
                  (feedState.isLoadingMore ? crossAxisCount : 0),
              itemBuilder: (context, index) {
                if (index >= seasons.length) {
                  return Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(TvTheme.radiusCard),
                    ),
                    child: const Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white38),
                        ),
                      ),
                    ),
                  );
                }

                final season = seasons[index];
                final isFirstCard = index == 0;
                final isLeftCol = (index % crossAxisCount) == 0;
                final isLastRow = index >= (seasons.length - crossAxisCount);

                return _TvBangumiCard(
                  season: season,
                  autofocus: isFirstCard,
                  focusNode: isFirstCard ? _firstCardFocusNode : null,
                  onDirection: (direction) {
                    if (isLeftCol && direction == TraversalDirection.left) {
                      return TvFocusCoordinator.instance
                          .focusTo(TvFocusId.navBangumi);
                    }
                    return false;
                  },
                  onFocusChange: (focused) {
                    if (focused) {
                      ref
                          .read(shellBackgroundProvider.notifier)
                          .showImage(season.cover);
                      if (index >= crossAxisCount) {
                        ref
                            .read(topBarDisplayModeProvider.notifier)
                            .showCompact();
                      } else {
                        ref
                            .read(topBarDisplayModeProvider.notifier)
                            .showFull();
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
    context.push(RoutePaths.bangumiPlayerWithSeasonId(season.seasonId));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return TvFocusable(
      focusNode: focusNode,
      autofocus: autofocus,
      isEntry: autofocus,
      enableEffects: false,
      onDirection: onDirection,
      onFocusChange: onFocusChange,
      onSelect: () => _handlePlayBangumi(context, ref),
      builder: (context, isFocused, child) {
        return AnimatedScale(
          scale: isFocused ? 1.04 : 1.0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 竖版纯净无边框影院海报图
              AspectRatio(
                aspectRatio: 3 / 4,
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
                      TvNetworkImage(imageUrl: season.cover),
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.78),
                              ],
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
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.62),
                              borderRadius:
                                  BorderRadius.circular(TvTheme.radiusPill),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.16),
                                width: 0.6,
                              ),
                            ),
                            child: Text(
                              '${season.score}分',
                              style: const TextStyle(
                                color: TvTheme.vipGold,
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
                          season.indexShow.isNotEmpty
                              ? season.indexShow
                              : season.order,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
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
                  child: Text(
                    season.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isFocused
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.88),
                      fontSize: 13.5,
                      fontWeight: isFocused ? FontWeight.w700 : FontWeight.w600,
                      height: 1.28,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
      child: const SizedBox.shrink(),
    );
  }
}
