import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/player/rail_video_binding.dart';
import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/tv_center_locked_scroll.dart';
import '../../../../models/video/video_item_model.dart';
import '../../../../widgets/tv_image.dart';
import '../../../main/presentation/providers/nav_rail_focus_provider.dart';
import '../providers/popular_player_provider.dart';
import '../providers/popular_provider.dart';

/// TV 全站热门视频流左侧悬浮导轨
class TvPopularRail extends ConsumerStatefulWidget {
  final FocusNode? activeCardFocusNode;

  const TvPopularRail({super.key, this.activeCardFocusNode});

  @override
  ConsumerState<TvPopularRail> createState() => _TvPopularRailState();
}

class _TvPopularRailState extends ConsumerState<TvPopularRail> {
  static const double _popularItemPitch = 86.0; // 卡片高 76 + 分隔间距 10
  static const double _railOverscan = 8;
  static const double _railVerticalOverscan = 4;

  final ScrollController _scrollController = ScrollController();
  late final TvLazyListState _railListState = TvLazyListState(
    controller: _scrollController,
    ownsController: false,
    estimatedItemExtent: _popularItemPitch,
  );
  final Map<String, FocusNode> _cardFocusNodes = {};
  bool _isRestoringFocus = false;
  int _restoreGeneration = 0;
  int _navigationGeneration = 0;
  String? _focusedBvid;
  Object? _contentFocusRegistration;

  FocusNode _getCardFocusNode(VideoItemModel video) {
    return _cardFocusNodes.putIfAbsent(
      video.bvid,
      () => FocusNode(debugLabel: 'PopularRailCard_${video.bvid}'),
    );
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _contentFocusRegistration = ref
            .read(navRailFocusServiceProvider)
            .registerContentFocusCallback(_restoreLastFocusedCard);
      }
    });
  }

  bool _focusCurrentCard({bool jumpFirst = false}) {
    if (!mounted) return false;
    final videos = ref.read(popularFeedProvider).videos;
    if (videos.isEmpty) return false;
    final resolved = ref.read(popularCurrentIndexProvider);
    final targetIdx = resolved >= 0 ? resolved : 0;
    final targetVideo = videos[targetIdx];
    final immediateNode = _getCardFocusNode(targetVideo);
    if (immediateNode.context?.mounted == true &&
        immediateNode.canRequestFocus) {
      immediateNode.requestFocus();
      TvCenterLockedScrollHelper.scrollToFocusedItem(
        controller: _scrollController,
        index: targetIdx,
        itemExtent: _popularItemPitch,
        additionalLeadingExtent: _railVerticalOverscan,
      );
      return true;
    }
    final gen = ++_restoreGeneration;
    _isRestoringFocus = true;
    RailVideoBinding.syncScrollAndFocus(
      scrollController: _scrollController,
      nodeForIndex: (index) {
        final currentVideos = ref.read(popularFeedProvider).videos;
        if (index >= 0 && index < currentVideos.length) {
          return _getCardFocusNode(currentVideos[index]);
        }
        return immediateNode;
      },
      targetIndex: targetIdx,
      isMounted: () => mounted && gen == _restoreGeneration,
      itemExtent: _popularItemPitch,
      additionalLeadingExtent: _railVerticalOverscan,
      jumpFirst: jumpFirst,
      onSettled: () {
        if (mounted && gen == _restoreGeneration) {
          _isRestoringFocus = false;
        }
      },
    );
    return false;
  }

  bool _restoreLastFocusedCard() {
    final bvid = _focusedBvid;
    if (bvid == null) return _focusCurrentCard(jumpFirst: false);
    final videos = ref.read(popularFeedProvider).videos;
    final index = videos.indexWhere((video) => video.bvid == bvid);
    if (index < 0) return _focusCurrentCard(jumpFirst: false);

    final targetVideo = videos[index];
    final targetNode = _getCardFocusNode(targetVideo);
    if (targetNode.context?.mounted == true && targetNode.canRequestFocus) {
      targetNode.requestFocus();
      return true;
    }

    TvCenterLockedScrollHelper.scrollToFocusedItem(
      controller: _scrollController,
      index: index,
      itemExtent: _popularItemPitch,
      additionalLeadingExtent: _railVerticalOverscan,
      animate: false,
    );
    final generation = ++_navigationGeneration;
    void attemptFocus(int attempt) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || generation != _navigationGeneration) return;
        final latestVideos = ref.read(popularFeedProvider).videos;
        final latestIndex = latestVideos.indexWhere(
          (video) => video.bvid == targetVideo.bvid,
        );
        if (latestIndex < 0) return;
        final latestNode = _getCardFocusNode(latestVideos[latestIndex]);
        if (latestNode.context?.mounted != true ||
            !latestNode.canRequestFocus) {
          if (attempt < 6) {
            attemptFocus(attempt + 1);
          }
          return;
        }
        latestNode.requestFocus();
      });
    }

    attemptFocus(0);
    return true;
  }

  bool _moveCardFocus(int fallbackIndex, TraversalDirection direction) {
    if (direction != TraversalDirection.up &&
        direction != TraversalDirection.down) {
      return false;
    }
    ref.read(popularPlayerProvider.notifier).resetIdleTimer();
    final videos = ref.read(popularFeedProvider).videos;
    if (videos.isEmpty) return true;
    final focusedIndex = _focusedBvid == null
        ? fallbackIndex
        : videos.indexWhere((video) => video.bvid == _focusedBvid);
    final currentIndex = focusedIndex < 0 ? fallbackIndex : focusedIndex;
    final targetIndex =
        currentIndex + (direction == TraversalDirection.down ? 1 : -1);

    if (targetIndex < 0) return false;
    if (targetIndex >= videos.length) {
      ref.read(popularFeedProvider.notifier).loadMore();
      return true;
    }

    final targetVideo = videos[targetIndex];
    final targetNode = _getCardFocusNode(targetVideo);
    if (targetNode.context?.mounted == true && targetNode.canRequestFocus) {
      _focusedBvid = targetVideo.bvid;
      targetNode.requestFocus();
      return true;
    }

    TvCenterLockedScrollHelper.scrollToFocusedItem(
      controller: _scrollController,
      index: targetIndex,
      itemExtent: _popularItemPitch,
      additionalLeadingExtent: _railVerticalOverscan,
      animate: false,
    );
    final generation = ++_navigationGeneration;
    void attemptFocus(int attempt) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || generation != _navigationGeneration) return;
        final latestVideos = ref.read(popularFeedProvider).videos;
        final latestIndex = latestVideos.indexWhere(
          (video) => video.bvid == targetVideo.bvid,
        );
        if (latestIndex < 0) return;
        final latestNode = _getCardFocusNode(latestVideos[latestIndex]);
        if (latestNode.context?.mounted != true ||
            !latestNode.canRequestFocus) {
          if (attempt < 6) {
            attemptFocus(attempt + 1);
          }
          return;
        }
        TvCenterLockedScrollHelper.scrollToFocusedItem(
          controller: _scrollController,
          index: latestIndex,
          itemExtent: _popularItemPitch,
          additionalLeadingExtent: _railVerticalOverscan,
          animate: false,
        );
        _focusedBvid = targetVideo.bvid;
        latestNode.requestFocus();
      });
    }

    attemptFocus(0);
    return true;
  }

  void _onScroll() {
    if (_scrollController.hasClients) {
      final maxScroll = _scrollController.position.maxScrollExtent;
      final currentScroll = _scrollController.position.pixels;
      if (maxScroll - currentScroll <= 300) {
        ref.read(popularFeedProvider.notifier).loadMore();
      }
    }
  }

  @override
  void deactivate() {
    try {
      ref.read(popularPlayerProvider.notifier).cancelAllTimers();
    } catch (_) {}
    super.deactivate();
  }

  @override
  void dispose() {
    try {
      final registration = _contentFocusRegistration;
      if (registration != null) {
        ref
            .read(navRailFocusServiceProvider)
            .unregisterContentFocusCallback(registration);
      }
    } catch (_) {}
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    for (final node in _cardFocusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final feedState = ref.watch(popularFeedProvider);
    final currentIndex = ref.watch(popularCurrentIndexProvider);
    final currentVideo = ref.watch(
      popularPlayerProvider.select((s) => s.currentVideo),
    );
    final notifier = ref.read(popularPlayerProvider.notifier);
    final videos = feedState.videos;

    // [SPEC-001 & SPEC-010] 纯享模式退出时，立即居中并将焦点精准自愈交接回当前播放项
    ref.listen(popularPlayerProvider.select((s) => s.isPurePlayback), (
      prev,
      isPure,
    ) {
      if (prev == true && !isPure) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _focusCurrentCard(jumpFirst: true);
          }
        });
      }
    });

    // [SPEC-010] 纯享模式切台期间预同步滚动偏移，保证返回打开导轨时目标卡片已在视窗正中
    ref.listen(popularCurrentIndexProvider, (prev, nextIdx) {
      if (nextIdx >= 0 && prev != nextIdx) {
        final playerState = ref.read(popularPlayerProvider);
        if (playerState.isPurePlayback || playerState.showControls) {
          TvCenterLockedScrollHelper.scrollToFocusedItem(
            controller: _scrollController,
            index: nextIdx,
            itemExtent: _popularItemPitch,
            additionalLeadingExtent: _railVerticalOverscan,
            animate: false,
          );
        }
      }
    });

    if (videos.isEmpty) {
      return const SizedBox.shrink();
    }

    return TvFocusGroup(
      id: TvFocusId.regionPopularRail,
      memoryKey: 'region.popular.rail',
      onFocusChange: (hasRailFocus) {
        if (!hasRailFocus) {
          // 焦点移出热门导轨（进入顶栏或分类Tab），第 0 毫秒立即灭活所有倒计时
          notifier.cancelAllTimers();
        } else {
          // 焦点进入热门导轨，启动 5 秒沉浸倒计时
          notifier.resetIdleTimer();
        }
      },
      enter: TvEnterBehavior.restore,
      horizontalEdge: TvEdgeBehavior.stop,
      verticalEdge: TvEdgeBehavior.leave,
      child: AnimatedContainer(
        key: const ValueKey('popular.rail.surface'),
        duration: resolveTvMotion(context, tokens.motionMedium),
        curve: tokens.enterCurve,
        width: 344,
        margin: EdgeInsetsDirectional.only(
          start: tokens.pageInset - 12,
          top: 4,
          bottom: 20,
        ),
        padding: const EdgeInsetsDirectional.fromSTEB(10, 10, 10, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 卡片纵向列表
            Expanded(
              child: TvLazyColumn(
                state: _railListState,
                focusGroupKey: 'popular.list',
                memoryKey: 'popular.list',
                itemCount: videos.length,
                spacing: 10,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: _railOverscan,
                  vertical: _railVerticalOverscan,
                ),
                findItemIndexCallback: (key) {
                  if (key is! ValueKey<String>) return null;
                  final currentVideos = ref.read(popularFeedProvider).videos;
                  final index = currentVideos.indexWhere(
                    (video) => video.bvid == key.value,
                  );
                  return index < 0 ? null : index;
                },
                itemBuilder: (context, index) {
                  final video = videos[index];
                  final isCurrentPlaying = RailVideoBinding.isCardPlaying(
                    video,
                    index,
                    activeVideo: currentVideo,
                    currentIndex: currentIndex,
                  );

                  return _PopularRailCard(
                    video: video,
                    rank: index + 1,
                    autofocus: false,
                    isPlaying: isCurrentPlaying,
                    focusNode: _getCardFocusNode(video),
                    onFocusChange: (focused) {
                      if (focused) {
                        _focusedBvid = video.bvid;
                        if (_isRestoringFocus && index != currentIndex) {
                          return;
                        }
                        notifier.resetIdleTimer();
                        notifier.scheduleHoverPlay(index);
                        // TV 居中锁定滚动：焦点移动至中间后锁定，列表滑动
                        TvCenterLockedScrollHelper.scrollToFocusedItem(
                          controller: _scrollController,
                          index: index,
                          itemExtent: _popularItemPitch,
                          additionalLeadingExtent: _railVerticalOverscan,
                        );
                      } else {
                        // [SPEC-001] 移开该卡片时立即取消悬停切播
                        notifier.cancelHoverPlay();
                      }
                    },
                    onDirection: (direction) {
                      // 在第 0 项按上方向键或左键，命名焦点转移回顶部「热门」Tab
                      if (direction == TraversalDirection.up && index == 0) {
                        notifier.cancelAllTimers();
                        return TvFocusCoordinator.instance.focusTo(
                          TvFocusId.navPopular,
                          beforeFocus: () => ref
                              .read(topBarDisplayModeProvider.notifier)
                              .showFull(),
                        );
                      }
                      if (direction == TraversalDirection.left) {
                        notifier.cancelAllTimers();
                        return TvFocusCoordinator.instance.focusTo(
                          TvFocusId.navPopular,
                          beforeFocus: () => ref
                              .read(topBarDisplayModeProvider.notifier)
                              .showFull(),
                        );
                      }
                      return _moveCardFocus(index, direction);
                    },
                    onSelect: () {
                      notifier.cancelHoverPlay();
                      if (isCurrentPlaying) {
                        // [SPEC-002] 已经在播放中：按 OK 切换 播放/暂停，绝不重新拉流打烂音画同步
                        notifier.togglePlay();
                      } else {
                        notifier.playAt(index);
                      }
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PopularRailCard extends ConsumerWidget {
  final VideoItemModel video;
  final int rank;
  final bool autofocus;
  final bool isPlaying;
  final FocusNode? focusNode;
  final ValueChanged<bool> onFocusChange;
  final VoidCallback onSelect;
  final TvDirectionCallback? onDirection;

  const _PopularRailCard({
    required this.video,
    required this.rank,
    this.autofocus = false,
    required this.isPlaying,
    this.focusNode,
    required this.onFocusChange,
    required this.onSelect,
    this.onDirection,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = TvMaterialTheme.of(context);
    return TvMaterialInteractiveSurface(
      stableKey: 'popular.card.${video.bvid}',
      focusNode: focusNode,
      autofocus: autofocus,
      ensureVisibleOnFocus: false,
      isEntry: rank == 1,
      focusOrder: (rank - 1).toDouble(),
      selected: isPlaying,
      onFocusChange: onFocusChange,
      onClick: onSelect,
      onDirection:
          onDirection ??
          (direction) {
            if (direction == TraversalDirection.left) {
              return TvFocusCoordinator.instance.focusTo(TvFocusId.navPopular);
            }
            return false;
          },
      semanticLabel: video.title,
      padding: const EdgeInsets.all(6),
      style: TvCardDefaults.style(theme),
      child: _PopularRailCardContent(
        video: video,
        rank: rank,
        isPlaying: isPlaying,
      ),
    );
  }
}

class _PopularRailCardContent extends StatelessWidget {
  const _PopularRailCardContent({
    required this.video,
    required this.rank,
    required this.isPlaying,
  });

  final VideoItemModel video;
  final int rank;
  final bool isPlaying;

  Color _rankColor(TvDesignSystem tokens) {
    if (rank == 1) return tokens.warning;
    if (rank == 2) return tokens.textPrimary;
    if (rank == 3) return tokens.accent;
    return tokens.textMuted;
  }

  @override
  Widget build(BuildContext context) {
    final theme = TvMaterialTheme.of(context);
    final tokens = TvDesignSystem.of(context);
    final ownerName = video.owner?.name.isNotEmpty == true
        ? video.owner!.name
        : 'UP主';
    final viewCount = video.stat?.view ?? 0;
    final titleColor = TvInteractiveContent.color(
      context,
      idle: isPlaying ? tokens.accent : tokens.textPrimary,
      focused: tokens.canvas,
      selected: isPlaying ? tokens.accent : tokens.textPrimary,
    );
    final metaColor = TvInteractiveContent.color(
      context,
      idle: tokens.textMuted,
      focused: Color.alphaBlend(
        tokens.textMuted.withValues(alpha: 0.56),
        tokens.canvas,
      ),
      selected: tokens.textMuted,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 缩略图与时长 + 排名徽章
        Stack(
          children: [
            ClipRRect(
              borderRadius: theme.shapes.small,
              child: SizedBox(
                width: 104,
                height: 64,
                child: video.pic.isNotEmpty
                    ? TvImage(imageUrl: video.pic, fit: BoxFit.cover)
                    : ColoredBox(color: tokens.glass),
              ),
            ),
            Positioned(
              left: 5,
              top: 5,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 1.5,
                ),
                decoration: BoxDecoration(
                  color: tokens.canvas.withValues(alpha: 0.84),
                  borderRadius: tokens.pillRadius,
                ),
                child: Text(
                  'TOP $rank',
                  style: TextStyle(
                    color: _rankColor(tokens),
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            if (video.duration > 0)
              Positioned(
                right: 4,
                bottom: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.canvas.withValues(alpha: 0.84),
                    borderRadius: tokens.pillRadius,
                  ),
                  child: Text(
                    Formatters.formatDuration(video.duration),
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(width: 10),

        // 视频信息
        Expanded(
          child: SizedBox(
            height: 64,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  video.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: titleColor,
                    fontSize: 12.5,
                    fontWeight: isPlaying ? FontWeight.w600 : FontWeight.w400,
                    height: 1.25,
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        ownerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: metaColor, fontSize: 11),
                      ),
                    ),
                    if (viewCount > 0) ...[
                      const SizedBox(width: 4),
                      Text(
                        Formatters.formatCount(viewCount),
                        style: TextStyle(color: metaColor, fontSize: 10),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
