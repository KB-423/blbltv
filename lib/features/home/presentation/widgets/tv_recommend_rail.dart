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
import '../providers/home_provider.dart';
import '../providers/recommend_player_provider.dart';

/// 推荐页左侧悬浮视频卡片导轨列表
/// 特性：
/// - 悬浮在全屏背景视频播放器左侧
/// - 竖向滚动，展示封面缩略图、标题、时长与UP主
/// - 轨道保持透明，正在播放项通过文字与卡片状态表达
/// - 向下移动超过首屏时，触发顶部栏第二行隐藏、第一行精简为图标
/// - OK 确定直接起播并隐藏导轨进入纯享播放
/// - 保留 DpadEnterBehavior.restore 焦点记忆
class TvRecommendRail extends ConsumerStatefulWidget {
  final FocusNode? activeCardFocusNode;

  const TvRecommendRail({super.key, this.activeCardFocusNode});

  @override
  ConsumerState<TvRecommendRail> createState() => _TvRecommendRailState();
}

class _TvRecommendRailState extends ConsumerState<TvRecommendRail> {
  static const double _railOverscan = 8;
  static const double _railVerticalOverscan = 4;
  static const double _railItemPitch = 98.0;

  final ScrollController _scrollController = ScrollController();
  late final TvLazyListState _railListState = TvLazyListState(
    controller: _scrollController,
    ownsController: false,
    estimatedItemExtent: _railItemPitch,
  );
  final Map<String, FocusNode> _cardFocusNodes = {};
  bool _isRestoringFocus = false;
  int _restoreGeneration = 0;
  int _prealignGeneration = 0;
  int _windowGeneration = 0;
  int _navigationGeneration = 0;
  String? _focusedBvid;
  Object? _contentFocusRegistration;
  bool _sessionFocusRecoveryScheduled = false;

  FocusNode _getCardFocusNode(VideoItemModel video) {
    return _cardFocusNodes.putIfAbsent(
      video.bvid,
      () => FocusNode(debugLabel: 'RecommendRailCard_${video.bvid}'),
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
    final videos = ref.read(homeFeedProvider).videos;
    if (videos.isEmpty) return false;
    final resolved = ref.read(recommendCurrentIndexProvider);
    final targetIdx = resolved >= 0 ? resolved : 0;
    final targetVideo = videos[targetIdx];
    final immediateNode = _getCardFocusNode(targetVideo);
    if (immediateNode.context?.mounted == true &&
        immediateNode.canRequestFocus) {
      immediateNode.requestFocus();
      TvCenterLockedScrollHelper.scrollToFocusedItem(
        controller: _scrollController,
        index: targetIdx,
        itemExtent: _railItemPitch,
        additionalLeadingExtent: _railVerticalOverscan,
      );
      return true;
    }
    final gen = ++_restoreGeneration;
    _isRestoringFocus = true;
    RailVideoBinding.syncScrollAndFocus(
      scrollController: _scrollController,
      nodeForIndex: (index) {
        final currentVideos = ref.read(homeFeedProvider).videos;
        if (index >= 0 && index < currentVideos.length) {
          return _getCardFocusNode(currentVideos[index]);
        }
        return immediateNode;
      },
      targetIndex: targetIdx,
      isMounted: () => mounted && gen == _restoreGeneration,
      itemExtent: _railItemPitch,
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
    final videos = ref.read(homeFeedProvider).videos;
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
      itemExtent: _railItemPitch,
      additionalLeadingExtent: _railVerticalOverscan,
      animate: false,
    );
    final generation = ++_navigationGeneration;
    void attemptFocus(int attempt) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || generation != _navigationGeneration) return;
        final latestVideos = ref.read(homeFeedProvider).videos;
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

  void _onScroll() {
    if (_scrollController.hasClients) {
      final maxScroll = _scrollController.position.maxScrollExtent;
      final currentScroll = _scrollController.position.pixels;
      if (maxScroll - currentScroll <= 300) {
        ref.read(homeFeedProvider.notifier).loadMore();
      }
    }
  }

  int? _indexOfBvid(String bvid) {
    final videos = ref.read(homeFeedProvider).videos;
    final index = videos.indexWhere((video) => video.bvid == bvid);
    return index < 0 ? null : index;
  }

  bool _moveCardFocus(int fallbackIndex, TraversalDirection direction) {
    if (direction != TraversalDirection.up &&
        direction != TraversalDirection.down) {
      return false;
    }
    ref.read(recommendPlayerProvider.notifier).resetIdleTimer();
    final videos = ref.read(homeFeedProvider).videos;
    if (videos.isEmpty) return true;
    final focusedIndex = _focusedBvid == null
        ? fallbackIndex
        : videos.indexWhere((video) => video.bvid == _focusedBvid);
    final currentIndex = focusedIndex < 0 ? fallbackIndex : focusedIndex;
    final targetIndex =
        currentIndex + (direction == TraversalDirection.down ? 1 : -1);

    if (targetIndex < 0) return false;
    if (targetIndex >= videos.length) {
      ref.read(homeFeedProvider.notifier).loadMore();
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
      itemExtent: _railItemPitch,
      additionalLeadingExtent: _railVerticalOverscan,
      animate: false,
    );
    final generation = ++_navigationGeneration;
    void attemptFocus(int attempt) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || generation != _navigationGeneration) return;
        final latestVideos = ref.read(homeFeedProvider).videos;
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
          itemExtent: _railItemPitch,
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

  void _handleVideoWindowChange(
    List<VideoItemModel> previous,
    List<VideoItemModel> next,
  ) {
    if (previous.isEmpty || next.isEmpty) return;
    final retainedBvids = next.map((video) => video.bvid).toSet();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final focusedNode = _focusedBvid == null
          ? null
          : _cardFocusNodes[_focusedBvid!];
      for (final entry in _cardFocusNodes.entries.toList()) {
        if (retainedBvids.contains(entry.key) ||
            identical(entry.value, focusedNode)) {
          continue;
        }
        _cardFocusNodes.remove(entry.key);
        entry.value.dispose();
      }
    });

    final anchorBvid =
        _focusedBvid ?? ref.read(recommendPlayerProvider).currentVideo?.bvid;
    if (anchorBvid == null || !_scrollController.hasClients) return;
    final oldIndex = previous.indexWhere((video) => video.bvid == anchorBvid);
    final newIndex = next.indexWhere((video) => video.bvid == anchorBvid);
    if (newIndex < 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _focusCurrentCard(jumpFirst: true);
        }
      });
      return;
    }
    if (oldIndex < 0 || oldIndex == newIndex) return;

    final oldPixels = _scrollController.position.pixels;
    final targetPixels = oldPixels + (newIndex - oldIndex) * _railItemPitch;
    final position = _scrollController.position;
    _scrollController.jumpTo(
      targetPixels.clamp(position.minScrollExtent, position.maxScrollExtent),
    );
    final generation = ++_windowGeneration;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          generation != _windowGeneration ||
          !_scrollController.hasClients) {
        return;
      }
      final focusedNode = _cardFocusNodes[anchorBvid];
      if (focusedNode?.context?.mounted == true &&
          focusedNode!.canRequestFocus &&
          !focusedNode.hasFocus) {
        focusedNode.requestFocus();
      }
    });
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
    final feedState = ref.watch(homeFeedProvider);
    final currentIndex = ref.watch(recommendCurrentIndexProvider);
    final currentVideo = ref.watch(
      recommendPlayerProvider.select((s) => s.currentVideo),
    );
    final hasCompletedColdBoot = ref.watch(
      recommendPlayerProvider.select((s) => s.hasCompletedColdBootFocus),
    );
    final notifier = ref.read(recommendPlayerProvider.notifier);
    final videos = feedState.videos;

    ref.listen(homeFeedProvider.select((s) => s.videos), (previous, next) {
      if (previous != null) {
        _handleVideoWindowChange(previous, next);
      }
    });

    // [SPEC-001 & SPEC-010] 纯享模式或控制层退出回到导轨时，立即居中并精确落焦到当前播放项
    ref.listen(
      recommendPlayerProvider.select((s) => (s.isPurePlayback, s.showControls)),
      (prev, next) {
        final (prevPure, prevControls) = prev ?? (false, false);
        final (nextPure, nextControls) = next;
        if ((prevPure || prevControls) && !nextPure && !nextControls) {
          _prealignGeneration++;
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
        final generation = ++_prealignGeneration;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || generation != _prealignGeneration) return;
          final playerState = ref.read(recommendPlayerProvider);
          if (!playerState.isPurePlayback && !playerState.showControls) return;
          TvCenterLockedScrollHelper.scrollToFocusedItem(
            controller: _scrollController,
            index: nextIdx,
            itemExtent: _railItemPitch,
            additionalLeadingExtent: _railVerticalOverscan,
            animate: false,
          );
        });
      }
    });

    if (videos.isEmpty) {
      return const SizedBox.shrink();
    }

    if (!_sessionFocusRecoveryScheduled) {
      _sessionFocusRecoveryScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || TvFocusCoordinator.instance.currentFocusId != null) {
          return;
        }
        final playerState = ref.read(recommendPlayerProvider);
        if (playerState.isPurePlayback || playerState.showControls) return;
        if (_focusCurrentCard(jumpFirst: true)) {
          notifier.resetIdleTimer();
        }
      });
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
        key: const ValueKey('home.recommend.rail.surface'),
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
            // 视频卡片列表
            Expanded(
              child: TvLazyColumn(
                state: _railListState,
                focusGroupKey: 'home.recommend.list',
                memoryKey: 'home.recommend.list',
                itemCount: videos.length + (feedState.isLoadingMore ? 1 : 0),
                spacing: 10,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: _railOverscan,
                  vertical: _railVerticalOverscan,
                ),
                findItemIndexCallback: (key) {
                  if (key is! ValueKey<String>) return null;
                  return _indexOfBvid(key.value);
                },
                itemBuilder: (context, index) {
                  if (index >= videos.length) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Center(
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              tokens.accent,
                            ),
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
                  return _RecommendRailCard(
                    key: ValueKey(video.bvid),
                    video: video,
                    index: index,
                    autofocus: !hasCompletedColdBoot && index == 0,
                    isPlaying: isCurrentlyPlaying,
                    focusNode: _getCardFocusNode(video),
                    onFocusChanged: (focused) {
                      if (focused) {
                        _focusedBvid = video.bvid;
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
                          itemExtent: _railItemPitch,
                          additionalLeadingExtent: _railVerticalOverscan,
                        );
                        // 倒数第 4 项及更后自动触发加载更多
                        if (index >= videos.length - 4) {
                          ref.read(homeFeedProvider.notifier).loadMore();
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
                        return TvFocusCoordinator.instance.focusTo(
                          TvFocusId.navRecommend,
                          beforeFocus: () => ref
                              .read(topBarDisplayModeProvider.notifier)
                              .showFull(),
                        );
                      }
                      return _moveCardFocus(index, direction);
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
    this.focusNode,
    required this.onFocusChanged,
    required this.onSelect,
    this.onDirection,
  });

  @override
  Widget build(BuildContext context) {
    final theme = TvMaterialTheme.of(context);
    return TvMaterialInteractiveSurface(
      stableKey: 'recommend.card.${video.bvid}',
      focusNode: focusNode,
      autofocus: autofocus,
      ensureVisibleOnFocus: false,
      isEntry: index == 0,
      focusOrder: index.toDouble(),
      onFocusChange: onFocusChanged,
      onClick: onSelect,
      onDirection: onDirection,
      selected: isPlaying,
      semanticLabel: video.title,
      padding: const EdgeInsets.all(5),
      style: TvCardDefaults.style(theme),
      child: SizedBox(
        height: 78,
        child: _RecommendRailCardContent(video: video, isPlaying: isPlaying),
      ),
    );
  }
}

class _RecommendRailCardContent extends StatelessWidget {
  const _RecommendRailCardContent({
    required this.video,
    required this.isPlaying,
  });

  final VideoItemModel video;
  final bool isPlaying;

  @override
  Widget build(BuildContext context) {
    final theme = TvMaterialTheme.of(context);
    final tokens = TvDesignSystem.of(context);
    final titleColor = TvInteractiveContent.color(
      context,
      idle: isPlaying ? tokens.accentCool : tokens.textPrimary,
      focused: tokens.canvas,
      selected: isPlaying ? tokens.accentCool : tokens.textPrimary,
    );
    final ownerColor = TvInteractiveContent.color(
      context,
      idle: tokens.textSecondary,
      focused: Color.alphaBlend(
        tokens.textMuted.withValues(alpha: 0.56),
        tokens.canvas,
      ),
      selected: tokens.textSecondary,
    );
    return Row(
      children: [
        Stack(
          children: [
            ClipRRect(
              borderRadius: theme.shapes.small,
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: TvImage(imageUrl: video.pic),
              ),
            ),
            Positioned(
              right: 4,
              bottom: 4,
              child: AnimatedContainer(
                duration: resolveTvMotion(context, tokens.motionFast),
                curve: tokens.enterCurve,
                padding: const EdgeInsets.symmetric(
                  horizontal: 5,
                  vertical: 1.5,
                ),
                decoration: BoxDecoration(
                  color: tokens.canvas.withValues(alpha: 0.86),
                  borderRadius: tokens.pillRadius,
                ),
                child: Text(
                  isPlaying ? '播放中' : Formatters.formatDuration(video.duration),
                  style: TextStyle(
                    color: isPlaying ? tokens.accentCool : tokens.textPrimary,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                video.title,
                maxLines: 2,
                style: TextStyle(
                  color: titleColor,
                  fontSize: 13,
                  fontWeight: isPlaying ? FontWeight.w700 : FontWeight.w600,
                  height: 1.24,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                video.owner?.name ?? '',
                maxLines: 1,
                style: TextStyle(color: ownerColor, fontSize: 10.5),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
