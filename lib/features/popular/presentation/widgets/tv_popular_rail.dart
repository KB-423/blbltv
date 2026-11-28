import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/player/rail_video_binding.dart';
import '../../../../core/theme/tv_theme.dart';
import '../../../../core/tv_focus/tv_focus.dart';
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
  static const double _popularItemExtent = 90.0; // 卡片高 80 + 分隔间距 10
  final ScrollController _scrollController = ScrollController();
  final Map<int, FocusNode> _cardFocusNodes = {};
  bool _isRestoringFocus = false;
  int _restoreGeneration = 0;

  FocusNode _getCardFocusNode(int index) {
    return _cardFocusNodes.putIfAbsent(
      index,
      () => FocusNode(debugLabel: 'PopularRailCard_$index'),
    );
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref
            .read(navRailFocusServiceProvider)
            .registerContentFocusCallback(() => _focusCurrentCard(jumpFirst: false));
      }
    });
  }

  void _focusCurrentCard({bool jumpFirst = false}) {
    if (!mounted) return;
    final videos = ref.read(popularFeedProvider).videos;
    if (videos.isEmpty) return;
    final resolved = ref.read(popularCurrentIndexProvider);
    final targetIdx = resolved >= 0 ? resolved : 0;
    final gen = ++_restoreGeneration;
    _isRestoringFocus = true;
    RailVideoBinding.syncScrollAndFocus(
      scrollController: _scrollController,
      nodeForIndex: _getCardFocusNode,
      targetIndex: targetIdx,
      isMounted: () => mounted && gen == _restoreGeneration,
      itemExtent: _popularItemExtent,
      jumpFirst: jumpFirst,
      onSettled: () {
        if (mounted && gen == _restoreGeneration) {
          _isRestoringFocus = false;
        }
      },
    );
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
      ref
          .read(navRailFocusServiceProvider)
          .registerContentFocusCallback(null);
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
    final feedState = ref.watch(popularFeedProvider);
    final currentIndex = ref.watch(popularCurrentIndexProvider);
    final currentVideo = ref.watch(
      popularPlayerProvider.select((s) => s.currentVideo),
    );
    final notifier = ref.read(popularPlayerProvider.notifier);
    final videos = feedState.videos;

    // [SPEC-001 & SPEC-010] 纯享模式退出时，立即居中并将焦点精准自愈交接回当前播放项
    ref.listen(popularPlayerProvider.select((s) => s.isPurePlayback), (prev, isPure) {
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
            itemExtent: _popularItemExtent,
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
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          width: 344,
          margin: const EdgeInsets.only(left: 52, top: 10, bottom: 28),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.48),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.12),
              width: 0.8,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.55),
                blurRadius: 32,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 顶栏微小标题指示
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: TvTheme.vipGold,
                        boxShadow: [
                          BoxShadow(
                            color: TvTheme.vipGold.withValues(alpha: 0.6),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      '全站热门榜',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      RailVideoBinding.formatCounter(
                        videos,
                        activeVideo: currentVideo,
                        currentIndex: currentIndex,
                      ),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.45),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),

              // 卡片纵向列表
              Expanded(
                child: ListView.separated(
                  controller: _scrollController,
                  itemCount: videos.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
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
                      focusNode: _getCardFocusNode(index),
                      onFocusChange: (focused) {
                        if (focused) {
                          if (_isRestoringFocus && index != currentIndex) {
                            return;
                          }
                          notifier.resetIdleTimer();
                          notifier.scheduleHoverPlay(index);
                          // TV 居中锁定滚动：焦点移动至中间后锁定，列表滑动
                          TvCenterLockedScrollHelper.scrollToFocusedItem(
                            controller: _scrollController,
                            index: index,
                            itemExtent: _popularItemExtent,
                          );
                          // 当焦点向下移出第 0 项 (进入第 2 个及以后) 时，通知顶部栏精简为图标模式
                          if (index > 0) {
                            ref.read(topBarDisplayModeProvider.notifier).showCompact();
                          } else {
                            ref.read(topBarDisplayModeProvider.notifier).showFull();
                          }
                        } else {
                          // [SPEC-001] 移开该卡片时立即取消悬停切播
                          notifier.cancelHoverPlay();
                        }
                      },
                      onDirection: (direction) {
                        // 在第 0 项按上方向键或左键，命名焦点转移回顶部「热门」Tab
                        if (direction == TraversalDirection.up && index == 0) {
                          notifier.cancelAllTimers();
                          TvFocusCoordinator.instance.focusTo(
                            TvFocusId.navPopular,
                            waitNextFrame: true,
                            beforeFocus: () => ref
                                .read(topBarDisplayModeProvider.notifier)
                                .showFull(),
                          );
                          return true;
                        }
                        if (direction == TraversalDirection.left) {
                          notifier.cancelAllTimers();
                          return TvFocusCoordinator.instance.focusTo(
                            TvFocusId.navPopular,
                            waitNextFrame: true,
                            beforeFocus: () => ref
                                .read(topBarDisplayModeProvider.notifier)
                                .showFull(),
                          );
                        }
                        return false;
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

  Color _getRankColor() {
    if (rank == 1) return const Color(0xFFFFD700); // 金牌
    if (rank == 2) return const Color(0xFFC0C0C0); // 银牌
    if (rank == 3) return const Color(0xFFCD7F32); // 铜牌
    return Colors.white54;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ownerName = video.owner?.name.isNotEmpty == true ? video.owner!.name : 'UP主';
    final viewCount = video.stat?.view ?? 0;

    return TvFocusable(
      focusNode: focusNode,
      autofocus: autofocus,
      isEntry: rank == 1,
      enableEffects: false,
      onFocusChange: onFocusChange,
      onDirection:
          onDirection ??
          (direction) {
            if (direction == TraversalDirection.left) {
              return TvFocusCoordinator.instance.focusTo(TvFocusId.navPopular);
            }
            return false;
          },
      onSelect: onSelect,
      child: const SizedBox.shrink(),
      builder: (context, isFocused, child) {
        final Color borderColor;
        final double borderWidth;
        final List<BoxShadow>? boxShadow;
        final Color bgColor;

        if (isFocused) {
          borderColor = Colors.white;
          borderWidth = 2.0;
          bgColor = Colors.white.withValues(alpha: 0.15);
          boxShadow = [
            BoxShadow(
              color: Colors.white.withValues(alpha: 0.28),
              blurRadius: 20,
              spreadRadius: 1,
            ),
          ];
        } else if (isPlaying) {
          borderColor = Colors.white.withValues(alpha: 0.24);
          borderWidth = 1.0;
          bgColor = Colors.white.withValues(alpha: 0.10);
          boxShadow = null;
        } else {
          borderColor = Colors.transparent;
          borderWidth = 0.8;
          bgColor = Colors.transparent;
          boxShadow = null;
        }

        return AnimatedScale(
          scale: isFocused ? 1.035 : 1.0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(TvTheme.radiusCard),
              border: Border.all(color: borderColor, width: borderWidth),
              boxShadow: boxShadow,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 缩略图与时长 + 排名徽章
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: SizedBox(
                        width: 104,
                        height: 64,
                        child: video.pic.isNotEmpty
                            ? TvImage(imageUrl: video.pic, fit: BoxFit.cover)
                            : Container(color: Colors.white10),
                      ),
                    ),
                    Positioned(
                      left: 5,
                      top: 5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
                          borderRadius:
                              BorderRadius.circular(TvTheme.radiusPill),
                        ),
                        child: Text(
                          'TOP $rank',
                          style: TextStyle(
                            color: _getRankColor(),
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
                              horizontal: 5, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.66),
                            borderRadius:
                                BorderRadius.circular(TvTheme.radiusPill),
                          ),
                          child: Text(
                            Formatters.formatDuration(video.duration),
                            style: const TextStyle(
                              color: Colors.white,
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
                          color: isFocused
                              ? Colors.white
                              : (isPlaying
                                    ? const Color(0xFFFF85AD)
                                    : Colors.white.withValues(alpha: 0.88)),
                          fontSize: 12.5,
                          fontWeight: isFocused || isPlaying ? FontWeight.w600 : FontWeight.w400,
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
                              style: TextStyle(
                                color: isFocused ? Colors.white70 : Colors.white38,
                                fontSize: 11,
                              ),
                            ),
                          ),
                          if (viewCount > 0) ...[
                            const SizedBox(width: 4),
                            Text(
                              Formatters.formatCount(viewCount),
                              style: const TextStyle(color: Colors.white38, fontSize: 10),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          ),
        );
      },
    );
  }
}
