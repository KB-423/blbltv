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
import '../providers/home_provider.dart';
import '../providers/recommend_player_provider.dart';

/// 推荐页左侧悬浮视频卡片导轨列表
/// 特性：
/// - 悬浮在全屏背景视频播放器左侧
/// - 竖向滚动，展示封面缩略图、标题、时长与UP主
/// - 正在播放项金色/粉色微光高亮
/// - 向下移动超过首屏时，触发顶部栏第二行隐藏、第一行精简为图标
/// - OK 确定直接起播并隐藏导轨进入纯享播放
/// - 保留 DpadEnterBehavior.restore 焦点记忆
class TvRecommendRail extends ConsumerStatefulWidget {
  final FocusNode? activeCardFocusNode;

  const TvRecommendRail({
    super.key,
    this.activeCardFocusNode,
  });

  @override
  ConsumerState<TvRecommendRail> createState() => _TvRecommendRailState();
}

class _TvRecommendRailState extends ConsumerState<TvRecommendRail> {
  final ScrollController _scrollController = ScrollController();
  final Map<int, FocusNode> _cardFocusNodes = {};
  bool _isRestoringFocus = false;
  int _restoreGeneration = 0;

  FocusNode _getCardFocusNode(int index) {
    return _cardFocusNodes.putIfAbsent(
      index,
      () => FocusNode(debugLabel: 'RecommendRailCard_$index'),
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
    final videos = ref.read(homeFeedProvider).videos;
    if (videos.isEmpty) return;
    final resolved = ref.read(recommendCurrentIndexProvider);
    final targetIdx = resolved >= 0 ? resolved : 0;
    final gen = ++_restoreGeneration;
    _isRestoringFocus = true;
    RailVideoBinding.syncScrollAndFocus(
      scrollController: _scrollController,
      nodeForIndex: _getCardFocusNode,
      targetIndex: targetIdx,
      isMounted: () => mounted && gen == _restoreGeneration,
      itemExtent: 88.0,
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
        ref.read(homeFeedProvider.notifier).loadMore();
      }
    }
  }

  @override
  void deactivate() {
    try {
      ref.read(recommendPlayerProvider.notifier).cancelAllTimers();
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
    final feedState = ref.watch(homeFeedProvider);
    final currentIndex = ref.watch(recommendCurrentIndexProvider);
    final currentVideo = ref.watch(
      recommendPlayerProvider.select((s) => s.currentVideo),
    );
    final hasCompletedColdBoot = ref.watch(
        recommendPlayerProvider.select((s) => s.hasCompletedColdBootFocus));
    final notifier = ref.read(recommendPlayerProvider.notifier);
    final videos = feedState.videos;

    // [SPEC-001 & SPEC-010] 纯享模式或控制层退出回到导轨时，立即居中并精确落焦到当前播放项
    ref.listen(
      recommendPlayerProvider.select((s) => (s.isPurePlayback, s.showControls)),
      (prev, next) {
        final (prevPure, prevControls) = prev ?? (false, false);
        final (nextPure, nextControls) = next;
        if ((prevPure || prevControls) && !nextPure && !nextControls) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              _focusCurrentCard(jumpFirst: true);
            }
          });
        }
      },
    );

    // [SPEC-010] 导轨隐匿期间（纯享切台/控制层打开）提前预对齐滚动位置，确保唤出时即处于目标居中态
    ref.listen(recommendCurrentIndexProvider, (prev, nextIdx) {
      if (nextIdx >= 0 && prev != nextIdx) {
        final playerState = ref.read(recommendPlayerProvider);
        if (playerState.isPurePlayback || playerState.showControls) {
          TvCenterLockedScrollHelper.scrollToFocusedItem(
            controller: _scrollController,
            index: nextIdx,
            itemExtent: 88.0,
            animate: false,
          );
        }
      }
    });

    if (videos.isEmpty) {
      return const SizedBox.shrink();
    }

    return TvFocusGroup(
      id: TvFocusId.regionHomeRail,
      memoryKey: 'region.home.rail',
      onFocusChange: (hasRailFocus) {
        if (!hasRailFocus) {
          // 焦点移出推荐导轨（进入顶栏或分类Tab），第 0 毫秒立即灭活所有倒计时
          notifier.cancelAllTimers();
        } else {
          // 焦点进入推荐导轨，启动 5 秒沉浸倒计时
          notifier.resetIdleTimer();
        }
      },
      enter: TvEnterBehavior.restore,
      horizontalEdge: TvEdgeBehavior.stop,
      verticalEdge: TvEdgeBehavior.leave,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        width: 330,
        margin: const EdgeInsets.only(left: 36, top: 12, bottom: 28),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.12),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.5),
              blurRadius: 28,
              offset: const Offset(0, 10),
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
                  const Icon(
                    Icons.auto_awesome_rounded,
                    size: 15,
                    color: TvTheme.biliPink,
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    '推荐视频流',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    RailVideoBinding.formatCounter(
                      videos,
                      activeVideo: currentVideo,
                      currentIndex: currentIndex,
                    ),
                    style: const TextStyle(
                      color: Colors.white38,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(color: Colors.white10, height: 12),

            // 视频卡片列表
            Expanded(
              child: ListView.separated(
                controller: _scrollController,
                itemCount: videos.length + (feedState.isLoadingMore ? 1 : 0),
                separatorBuilder: (context, index) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  if (index >= videos.length) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Center(
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(TvTheme.biliPink),
                          ),
                        ),
                      ),
                    );
                  }

                  final video = videos[index];
                  final isCurrentlyPlaying = RailVideoBinding.isCardPlaying(
                    video,
                    index,
                    activeVideo: currentVideo,
                    currentIndex: currentIndex,
                  );
                  final isLast = index == videos.length - 1;

                  return _RecommendRailCard(
                    key: ValueKey(video.bvid),
                    video: video,
                    index: index,
                    autofocus: !hasCompletedColdBoot && index == 0,
                    isPlaying: isCurrentlyPlaying,
                    isLast: isLast,
                    focusNode: _getCardFocusNode(index),
                    onFocusChanged: (focused) {
                      if (focused) {
                        if (_isRestoringFocus && index != currentIndex) {
                          return;
                        }
                        if (!hasCompletedColdBoot) {
                          notifier.markColdBootFocusCompleted();
                        }
                        notifier.resetIdleTimer();
                        // 规划 3 秒停留自动切换视频
                        notifier.scheduleHoverPlay(index);
                        // TV 居中锁定滚动：焦点移动至中间后锁定，列表滑动
                        TvCenterLockedScrollHelper.scrollToFocusedItem(
                          controller: _scrollController,
                          index: index,
                          itemExtent: 88.0,
                        );
                        // 倒数第 4 项及更后自动触发加载更多
                        if (index >= videos.length - 4) {
                          ref.read(homeFeedProvider.notifier).loadMore();
                        }
                        // 当焦点向下移出第 0 项时，通知顶部栏精简为图标模式
                        if (index > 0) {
                          ref
                              .read(topBarDisplayModeProvider.notifier)
                              .showCompact();
                        } else {
                          ref
                              .read(topBarDisplayModeProvider.notifier)
                              .showFull();
                        }
                      } else {
                        // [SPEC-001] 移开该卡片时立即取消悬停切播
                        notifier.cancelHoverPlay();
                      }
                    },
                    onDirection: (direction) {
                      // 在第 0 项按上方向键，命名焦点转移回顶部「推荐」Tab
                      if (direction == TraversalDirection.up && index == 0) {
                        notifier.cancelAllTimers();
                        TvFocusCoordinator.instance.focusTo(
                          TvFocusId.navRecommend,
                          waitNextFrame: true,
                          beforeFocus: () => ref
                              .read(topBarDisplayModeProvider.notifier)
                              .showFull(),
                        );
                        return true;
                      }
                      // 若在最后一项按向下键，主动触发追加加载
                      if (direction == TraversalDirection.down && isLast) {
                        notifier.resetIdleTimer();
                        ref.read(homeFeedProvider.notifier).loadMore();
                        return true;
                      }
                      return false;
                    },
                    onSelect: () {
                      notifier.cancelHoverPlay();
                      if (isCurrentlyPlaying) {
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

class _RecommendRailCard extends StatelessWidget {
  final VideoItemModel video;
  final int index;
  final bool autofocus;
  final bool isPlaying;
  final bool isLast;
  final FocusNode? focusNode;
  final ValueChanged<bool> onFocusChanged;
  final VoidCallback onSelect;
  final TvDirectionCallback? onDirection;

  const _RecommendRailCard({
    super.key,
    required this.video,
    required this.index,
    this.autofocus = false,
    required this.isPlaying,
    this.isLast = false,
    this.focusNode,
    required this.onFocusChanged,
    required this.onSelect,
    this.onDirection,
  });

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      focusNode: focusNode,
      autofocus: autofocus,
      isEntry: index == 0,
      onFocusChange: onFocusChanged,
      onSelect: onSelect,
      onDirection: onDirection,
      child: const SizedBox.shrink(),
      builder: (context, isFocused, child) {

        final Color borderColor;
        final double borderWidth;
        final Color bgColor;
        final List<BoxShadow> boxShadow;

        if (isFocused) {
          borderColor = Colors.white;
          borderWidth = 2.0;
          bgColor = Colors.white.withValues(alpha: 0.16);
          boxShadow = [
            BoxShadow(
              color: Colors.white.withValues(alpha: 0.35),
              blurRadius: 16,
              spreadRadius: 1,
            ),
          ];
        } else if (isPlaying) {
          borderColor = const Color(0xFFFF6699).withValues(alpha: 0.7);
          borderWidth = 1.4;
          bgColor = const Color(0xFFFF6699).withValues(alpha: 0.08);
          boxShadow = [
            BoxShadow(
              color: const Color(0xFFFF6699).withValues(alpha: 0.25),
              blurRadius: 10,
            ),
          ];
        } else {
          borderColor = Colors.white.withValues(alpha: 0.08);
          borderWidth = 1.0;
          bgColor = Colors.white.withValues(alpha: 0.04);
          boxShadow = const [];
        }

        return AnimatedScale(
          scale: isFocused ? 1.04 : 1.0,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            height: 78,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: borderColor,
                width: borderWidth,
              ),
              boxShadow: boxShadow,
            ),
            child: Row(
              children: [
                // 封面缩略图与时长
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: AspectRatio(
                        aspectRatio: 16 / 10,
                        child: TvImage(imageUrl: video.pic),
                      ),
                    ),
                    // 正在播放微光角标或时长
                    Positioned(
                      right: 4,
                      bottom: 4,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.75),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          isPlaying
                              ? '播放中'
                              : Formatters.formatDuration(video.duration),
                          style: TextStyle(
                            color: isPlaying ? TvTheme.biliPink : Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 10),

                // 标题与 UP 主
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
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
                          fontSize: 12,
                          fontWeight: isFocused || isPlaying
                              ? FontWeight.w600
                              : FontWeight.normal,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.account_circle_outlined,
                            size: 11,
                            color: Colors.white38,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              video.owner?.name ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white38,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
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
