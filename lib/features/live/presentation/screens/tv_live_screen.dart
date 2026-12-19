import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/utils/formatters.dart';
import '../../../player/presentation/tv_media_dispatcher.dart';
import '../../../../widgets/tv_image.dart';
import '../../../../widgets/tv_scaffold.dart';
import '../../../../widgets/tv_status_view.dart';
import '../../../main/presentation/providers/nav_rail_focus_provider.dart';
import '../../data/models/live_room_item_model.dart';
import '../providers/live_provider.dart';

/// TV 直播专区屏幕 (全量真实官方接口，零Mock)
class TvLiveScreen extends ConsumerStatefulWidget {
  const TvLiveScreen({super.key});

  @override
  ConsumerState<TvLiveScreen> createState() => _TvLiveScreenState();
}

class _TvLiveScreenState extends ConsumerState<TvLiveScreen> {
  final ScrollController _scrollController = ScrollController();
  late final TvLazyListState _gridListState = TvLazyListState(
    controller: _scrollController,
    ownsController: false,
  );
  final FocusNode _firstCardFocusNode = FocusNode(debugLabel: 'LiveFirstCardFocus');
  final TvFocusMemoryController _contentFocusMemory = TvFocusMemoryController(
    debugLabel: 'LiveContentFocusMemory',
  );
  NavRailFocusService? _navFocusService;
  Object? _contentFocusRegistration;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final service = ref.read(navRailFocusServiceProvider);
      _navFocusService = service;
      _contentFocusRegistration = service.registerContentFocusCallback(_restoreContentFocus);
    });
  }

  bool _restoreContentFocus() {
    if (_contentFocusMemory.restore()) return true;
    if (TvFocusRuntime.current?.focusGroupByKey('live.grid') == true) {
      return true;
    }
    if (_firstCardFocusNode.canRequestFocus) {
      _firstCardFocusNode.requestFocus();
      return true;
    }
    return TvFocusCoordinator.instance.focusTo(TvFocusId.regionLiveGrid);
  }

  @override
  void dispose() {
    final registration = _contentFocusRegistration;
    if (registration != null) {
      _navFocusService?.unregisterContentFocusCallback(registration);
    }
    _contentFocusMemory.dispose();
    _scrollController.dispose();
    _firstCardFocusNode.dispose();
    try {
      ref.read(topBarDisplayModeProvider.notifier).showFull();
    } on StateError catch (e) {
      debugPrint('[TvLiveScreen] dispose 时容器已销毁: $e');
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
    final feedState = ref.watch(liveFeedProvider);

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
                  stableKey: 'live.refresh',
                  variant: TvButtonVariant.text,
                  onDirection: (direction) {
                    if (direction == TraversalDirection.left ||
                        direction == TraversalDirection.up) {
                      return TvFocusCoordinator.instance.focusTo(TvFocusId.navLive);
                    }
                    return false;
                  },
                  onClick: () => ref.read(liveFeedProvider.notifier).refresh(),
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
                  stableKey: 'live.scrollTop',
                  variant: TvButtonVariant.text,
                  onClick: _scrollToTop,
                  onDirection: (direction) {
                    if (direction == TraversalDirection.left ||
                        direction == TraversalDirection.up) {
                      return TvFocusCoordinator.instance.focusTo(TvFocusId.navLive);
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

  Widget _buildBody(LiveState feedState) {
    if (feedState.isLoading && feedState.rooms.isEmpty) {
      return const TvLoadingView(message: '正在获取直播大厅精彩内容...');
    }

    if (feedState.error != null && feedState.rooms.isEmpty) {
      return TvErrorView(
        error: feedState.error!,
        onRetry: () => ref.read(liveFeedProvider.notifier).refresh(),
      );
    }

    final rooms = feedState.rooms;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final bool isShortViewport = constraints.maxHeight < 650;
        const double spacing = 16.0;

        int crossAxisCount = 4;
        if (width < 900) {
          crossAxisCount = isShortViewport ? 3 : 2;
        } else if (width < 1250) {
          crossAxisCount = isShortViewport ? 4 : 3;
        }

        final double totalHorizontalPadding = spacing * (crossAxisCount - 1);
        final double cardWidth = (width - totalHorizontalPadding) / crossAxisCount;
        final double coverHeight = cardWidth * 9 / 16;
        final double textHeight = 86.0;
        final double cardHeight = coverHeight + textHeight;
        final double childAspectRatio = cardWidth / cardHeight;

        return NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification is ScrollEndNotification) {
              if (notification.metrics.extentAfter < 500) {
                ref.read(liveFeedProvider.notifier).loadMore();
              }
            }
            return false;
          },
          child: TvFocusGroup(
            id: TvFocusId.regionLiveGrid,
            memoryKey: 'region.live.grid',
            enter: TvEnterBehavior.restore,
            child: TvLazyVerticalGrid(
              state: _gridListState,
              focusGroupKey: 'live.grid',
              memoryKey: 'region.live.grid',
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: spacing,
              mainAxisSpacing: spacing,
              childAspectRatio: childAspectRatio,
              cacheExtent: 720,
              contentPadding: const EdgeInsets.fromLTRB(6, 6, 6, 40),
              itemCount: rooms.length + (feedState.isLoadingMore ? crossAxisCount : 0),
              itemBuilder: (context, index) {
                if (index >= rooms.length) {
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

                final room = rooms[index];
                final isFirstCard = index == 0;
                final isLeftCol = (index % crossAxisCount) == 0;
                final isTopRow = index < crossAxisCount;
                final isLastRow = index >= (rooms.length - crossAxisCount);

                return _TvLiveCard(
                  room: room,
                  autofocus: false,
                  isEntry: isFirstCard,
                  focusNode: isFirstCard ? _firstCardFocusNode : null,
                  onOpenRoom: () async {
                    await TvMediaDispatcher.openLive(context, room.roomId, room: room);
                    if (!mounted) return;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) {
                        _restoreContentFocus();
                      }
                    });
                  },
                  onDirection: (direction) {
                    if (isTopRow && direction == TraversalDirection.up) {
                      ref.read(topBarDisplayModeProvider.notifier).showFull();
                      return TvFocusCoordinator.instance.focusTo(TvFocusId.navLive);
                    }
                    if (isLeftCol && direction == TraversalDirection.left) {
                      return TvFocusCoordinator.instance.focusTo(TvFocusId.navLive);
                    }
                    return false;
                  },
                  onFocusChange: (focused) {
                    if (focused) {
                      if (index >= crossAxisCount) {
                        ref.read(topBarDisplayModeProvider.notifier).showCompact();
                      } else {
                        ref.read(topBarDisplayModeProvider.notifier).showFull();
                      }
                      if (isLastRow) {
                        ref.read(liveFeedProvider.notifier).loadMore();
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

class _TvLiveCard extends StatelessWidget {
  final LiveRoomItemModel room;
  final bool autofocus;
  final bool isEntry;
  final FocusNode? focusNode;
  final VoidCallback onOpenRoom;
  final TvDirectionCallback? onDirection;
  final ValueChanged<bool>? onFocusChange;

  const _TvLiveCard({
    required this.room,
    this.autofocus = false,
    this.isEntry = false,
    this.focusNode,
    required this.onOpenRoom,
    this.onDirection,
    this.onFocusChange,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final coverUrl = room.cover.isNotEmpty ? room.cover : room.userCover;
    final area = room.areaName.isNotEmpty ? room.areaName : room.areaV2Name;

    final theme = TvMaterialTheme.of(context);
    return TvMaterialInteractiveSurface(
      stableKey: 'live.card.${room.roomId}',
      focusNode: focusNode,
      autofocus: autofocus,
      isEntry: isEntry,
      onClick: onOpenRoom,
      onDirection: onDirection,
      onFocusChange: onFocusChange,
      semanticLabel: room.title,
      style: TvCardDefaults.style(theme),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 封面图 + 人气徽章 + 分区
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                TvNetworkImage(imageUrl: coverUrl),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          tokens.canvas.withValues(alpha: 0.20),
                          tokens.canvas.withValues(alpha: 0.88),
                        ],
                        stops: const [0.4, 0.7, 1.0],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 8,
                  right: 8,
                  bottom: 6,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // 在线人气
                      Row(
                        children: [
                          Icon(Icons.whatshot_rounded, size: 14, color: tokens.accent),
                          const SizedBox(width: 3),
                          Text(
                            Formatters.formatCount(room.online),
                            style: TextStyle(
                              color: tokens.textPrimary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      // 分区标签
                      if (area.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: tokens.canvas.withValues(alpha: 0.78),
                            borderRadius: tokens.cardRadius,
                          ),
                          child: Text(
                            area,
                            style: TextStyle(color: tokens.textSecondary, fontSize: 11),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // 标题与主播
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final titleColor = TvInteractiveContent.color(
                          context,
                          idle: tokens.textPrimary,
                          focused: tokens.canvas,
                          selected: tokens.textPrimary,
                        );
                        return Text(
                          room.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: titleColor,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            height: 1.32,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      ClipOval(
                        child: SizedBox(width: 16, height: 16, child: TvImage(imageUrl: room.face)),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Builder(
                          builder: (context) {
                            final ownerColor = TvInteractiveContent.color(
                              context,
                              idle: tokens.textSecondary,
                              focused: Color.alphaBlend(
                                tokens.textMuted.withValues(alpha: 0.56),
                                tokens.canvas,
                              ),
                              selected: tokens.textSecondary,
                            );
                            return Text(
                              room.uname,
                              maxLines: 1,
                              style: TextStyle(
                                color: ownerColor,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
