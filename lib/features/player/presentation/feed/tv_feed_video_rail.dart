import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/player/rail_video_binding.dart';
import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../core/utils/tv_center_locked_scroll.dart';
import '../../../../models/video/video_item_model.dart';
import '../../../home/presentation/providers/recommend_player_state.dart';
import '../../../main/presentation/providers/nav_rail_focus_provider.dart';
import 'tv_feed_stream_player_notifier.dart';

typedef TvFeedRailCardContentBuilder = Widget Function(
  BuildContext context,
  VideoItemModel video,
  int index,
  bool isPlaying,
);

/// 推荐流 / 热门流共享的左侧悬浮视频卡片导轨。
///
/// 统一维护居中锁定滚动、焦点记忆恢复、队列窗口裁剪补偿、纯享退出焦点自愈与按 OK 手动切播；
/// 推荐页与热门页仅通过数据源 Provider 与 [cardContentBuilder] 差异化装配。
class TvFeedVideoRail extends ConsumerStatefulWidget {
  final ProviderListenable<List<VideoItemModel>> videosProvider;
  final ProviderListenable<bool> isLoadingMoreProvider;
  final ProviderListenable<RecommendPlayerState> playerProvider;
  final ProviderListenable<int> currentIndexProvider;
  final TvFeedStreamPlayerNotifier Function(WidgetRef ref) readPlayerNotifier;
  final VoidCallback Function(WidgetRef ref) readLoadMore;

  final TvFocusId regionFocusId;
  final TvFocusId topNavFocusId;
  final String regionMemoryKey;
  final String listFocusGroupKey;
  final String surfaceKey;
  final String cardKeyPrefix;
  final String focusDebugPrefix;
  final String logTag;

  final double itemPitch;
  final EdgeInsetsGeometry cardPadding;
  final bool enableColdBootAutofocus;
  final bool enableSessionFocusRecovery;
  final bool enableLeftToTopNav;
  final bool showLoadingMoreSpinner;
  final FocusNode? activeCardFocusNode;
  final TvFeedRailCardContentBuilder cardContentBuilder;

  const TvFeedVideoRail({
    super.key,
    required this.videosProvider,
    required this.isLoadingMoreProvider,
    required this.playerProvider,
    required this.currentIndexProvider,
    required this.readPlayerNotifier,
    required this.readLoadMore,
    required this.regionFocusId,
    required this.topNavFocusId,
    required this.regionMemoryKey,
    required this.listFocusGroupKey,
    required this.surfaceKey,
    required this.cardKeyPrefix,
    required this.focusDebugPrefix,
    required this.logTag,
    required this.itemPitch,
    required this.cardPadding,
    required this.cardContentBuilder,
    this.enableColdBootAutofocus = false,
    this.enableSessionFocusRecovery = false,
    this.enableLeftToTopNav = false,
    this.showLoadingMoreSpinner = false,
    this.activeCardFocusNode,
  });

  @override
  ConsumerState<TvFeedVideoRail> createState() => _TvFeedVideoRailState();
}

class _TvFeedVideoRailState extends ConsumerState<TvFeedVideoRail> {
  static const double _railOverscan = 8;
  static const double _railVerticalOverscan = 12;

  final ScrollController _scrollController = ScrollController();
  late final TvLazyListState _railListState = TvLazyListState(
    controller: _scrollController,
    ownsController: false,
    estimatedItemExtent: widget.itemPitch,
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
      () => FocusNode(debugLabel: '${widget.focusDebugPrefix}_${video.bvid}'),
    );
  }

  void _lockCardSlot(int index) {
    TvCenterLockedScrollHelper.scrollToFocusedItem(
      controller: _scrollController,
      index: index,
      itemExtent: widget.itemPitch,
      additionalLeadingExtent: _railVerticalOverscan,
      animate: false,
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
    final videos = ref.read(widget.videosProvider);
    if (videos.isEmpty) return false;
    final resolved = ref.read(widget.currentIndexProvider);
    final targetIdx = resolved >= 0 ? resolved : 0;
    final targetVideo = videos[targetIdx];
    final immediateNode = _getCardFocusNode(targetVideo);
    if (immediateNode.context?.mounted == true && immediateNode.canRequestFocus) {
      immediateNode.requestFocus();
      return true;
    }
    final gen = ++_restoreGeneration;
    _isRestoringFocus = true;
    RailVideoBinding.syncScrollAndFocus(
      scrollController: _scrollController,
      nodeForIndex: (index) {
        final currentVideos = ref.read(widget.videosProvider);
        if (index >= 0 && index < currentVideos.length) {
          return _getCardFocusNode(currentVideos[index]);
        }
        return immediateNode;
      },
      targetIndex: targetIdx,
      isMounted: () => mounted && gen == _restoreGeneration,
      itemExtent: widget.itemPitch,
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
    final videos = ref.read(widget.videosProvider);
    final index = videos.indexWhere((video) => video.bvid == bvid);
    if (index < 0) return _focusCurrentCard(jumpFirst: false);

    final targetVideo = videos[index];
    final targetNode = _getCardFocusNode(targetVideo);
    if (targetNode.context?.mounted == true && targetNode.canRequestFocus) {
      targetNode.requestFocus();
      return true;
    }

    _lockCardSlot(index);
    final generation = ++_navigationGeneration;
    void attemptFocus(int attempt) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || generation != _navigationGeneration) return;
        final latestVideos = ref.read(widget.videosProvider);
        final latestIndex =
            latestVideos.indexWhere((video) => video.bvid == targetVideo.bvid);
        if (latestIndex < 0) return;
        final latestNode = _getCardFocusNode(latestVideos[latestIndex]);
        if (latestNode.context?.mounted != true || !latestNode.canRequestFocus) {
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
        widget.readLoadMore(ref)();
      }
    }
  }

  int? _indexOfBvid(String bvid) {
    final videos = ref.read(widget.videosProvider);
    final index = videos.indexWhere((video) => video.bvid == bvid);
    return index < 0 ? null : index;
  }

  bool _moveCardFocus(int fallbackIndex, TraversalDirection direction) {
    if (direction != TraversalDirection.up && direction != TraversalDirection.down) {
      return false;
    }
    widget.readPlayerNotifier(ref).resetIdleTimer();
    final videos = ref.read(widget.videosProvider);
    if (videos.isEmpty) return true;
    final focusedIndex = _focusedBvid == null
        ? fallbackIndex
        : videos.indexWhere((video) => video.bvid == _focusedBvid);
    final currentIndex = focusedIndex < 0 ? fallbackIndex : focusedIndex;
    final targetIndex =
        currentIndex + (direction == TraversalDirection.down ? 1 : -1);

    if (targetIndex < 0) return false;
    if (targetIndex >= videos.length) {
      widget.readLoadMore(ref)();
      return true;
    }

    final targetVideo = videos[targetIndex];
    final targetNode = _getCardFocusNode(targetVideo);
    if (targetNode.context?.mounted == true && targetNode.canRequestFocus) {
      _focusedBvid = targetVideo.bvid;
      targetNode.requestFocus();
      return true;
    }

    _railListState.scrollToItem(targetIndex, animate: false);
    final generation = ++_navigationGeneration;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != _navigationGeneration) return;
      final latestVideos = ref.read(widget.videosProvider);
      final latestIndex =
          latestVideos.indexWhere((video) => video.bvid == targetVideo.bvid);
      if (latestIndex < 0) return;
      final latestNode = _getCardFocusNode(latestVideos[latestIndex]);
      if (latestNode.context?.mounted == true && latestNode.canRequestFocus) {
        _focusedBvid = targetVideo.bvid;
        latestNode.requestFocus();
      }
    });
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
      final focusedNode = _focusedBvid == null ? null : _cardFocusNodes[_focusedBvid!];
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
        _focusedBvid ?? ref.read(widget.playerProvider).currentVideo?.bvid;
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
    final targetPixels = oldPixels + (newIndex - oldIndex) * widget.itemPitch;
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
      widget.readPlayerNotifier(ref).cancelAllTimers();
    } on StateError catch (e) {
      debugPrint('[${widget.logTag}] 生命周期清理时容器已销毁: $e');
    }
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
    } on StateError catch (e) {
      debugPrint('[${widget.logTag}] 生命周期清理时容器已销毁: $e');
    }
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
    final theme = TvMaterialTheme.of(context);
    final videos = ref.watch(widget.videosProvider);
    final isLoadingMore = ref.watch(widget.isLoadingMoreProvider);
    final currentIndex = ref.watch(widget.currentIndexProvider);
    final currentVideo =
        ref.watch(widget.playerProvider.select((s) => s.currentVideo));
    final hasCompletedColdBoot = ref.watch(
      widget.playerProvider.select((s) => s.hasCompletedColdBootFocus),
    );
    final notifier = widget.readPlayerNotifier(ref);

    ref.listen(widget.videosProvider, (previous, next) {
      if (previous != null) {
        _handleVideoWindowChange(previous, next);
      }
    });

    // [SPEC-001 & SPEC-010] 纯享模式或控制层退出回到导轨时，立即居中并精确落焦到当前播放项
    ref.listen(
      widget.playerProvider.select((s) => (s.isPurePlayback, s.showControls)),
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

    // [SPEC-010] 导轨隐匿期间提前预对齐滚动位置，确保唤出时即处于目标居中态
    ref.listen(widget.currentIndexProvider, (prev, nextIdx) {
      if (nextIdx >= 0 && prev != nextIdx) {
        final generation = ++_prealignGeneration;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || generation != _prealignGeneration) return;
          final playerState = ref.read(widget.playerProvider);
          if (!playerState.isPurePlayback && !playerState.showControls) return;
          TvCenterLockedScrollHelper.scrollToFocusedItem(
            controller: _scrollController,
            index: nextIdx,
            itemExtent: widget.itemPitch,
            additionalLeadingExtent: _railVerticalOverscan,
            animate: false,
          );
        });
      }
    });

    if (videos.isEmpty) {
      return const SizedBox.shrink();
    }

    if (widget.enableSessionFocusRecovery && !_sessionFocusRecoveryScheduled) {
      _sessionFocusRecoveryScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || TvFocusCoordinator.instance.currentFocusId != null) {
          return;
        }
        final playerState = ref.read(widget.playerProvider);
        if (playerState.isPurePlayback || playerState.showControls) return;
        if (_focusCurrentCard(jumpFirst: true)) {
          notifier.resetIdleTimer();
        }
      });
    }

    final itemCount =
        videos.length + (widget.showLoadingMoreSpinner && isLoadingMore ? 1 : 0);

    return TvFocusGroup(
      id: widget.regionFocusId,
      memoryKey: widget.regionMemoryKey,
      onFocusChange: (hasRailFocus) {
        if (!hasRailFocus) {
          notifier.cancelAllTimers();
        } else {
          notifier.resetIdleTimer();
        }
      },
      enter: TvEnterBehavior.restore,
      horizontalEdge: TvEdgeBehavior.stop,
      verticalEdge: TvEdgeBehavior.leave,
      child: AnimatedContainer(
        key: ValueKey(widget.surfaceKey),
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
            Expanded(
              child: TvLazyColumn(
                state: _railListState,
                focusAlignment: TvLazyFocusAlignment.center,
                focusGroupKey: widget.listFocusGroupKey,
                memoryKey: widget.listFocusGroupKey,
                cacheExtent: 640,
                itemCount: itemCount,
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
                            valueColor:
                                AlwaysStoppedAnimation<Color>(tokens.accent),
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

                  return TvMaterialInteractiveSurface(
                    key: ValueKey(video.bvid),
                    stableKey: '${widget.cardKeyPrefix}.${video.bvid}',
                    focusNode: _getCardFocusNode(video),
                    autofocus: widget.enableColdBootAutofocus &&
                        !hasCompletedColdBoot &&
                        index == 0,
                    ensureVisibleOnFocus: false,
                    isEntry: index == 0,
                    focusOrder: index.toDouble(),
                    selected: isCurrentlyPlaying,
                    semanticLabel: video.title,
                    padding: widget.cardPadding,
                    style: TvCardDefaults.style(theme),
                    onFocusChange: (focused) {
                      if (!focused) return;
                      _focusedBvid = video.bvid;
                      if (_isRestoringFocus && index != currentIndex) {
                        return;
                      }
                      if (widget.enableColdBootAutofocus &&
                          !hasCompletedColdBoot) {
                        notifier.markColdBootFocusCompleted();
                      }
                      if (index > 0) {
                        ref.read(topBarDisplayModeProvider.notifier).hide();
                      } else {
                        ref.read(topBarDisplayModeProvider.notifier).showFull();
                      }
                      notifier.resetIdleTimer();
                      if (index >= videos.length - 4) {
                        widget.readLoadMore(ref)();
                      }
                    },
                    onDirection: (direction) {
                      if ((direction == TraversalDirection.up && index == 0) ||
                          (widget.enableLeftToTopNav &&
                              direction == TraversalDirection.left)) {
                        notifier.cancelAllTimers();
                        return TvFocusCoordinator.instance.focusTo(
                          widget.topNavFocusId,
                          beforeFocus: () => ref
                              .read(topBarDisplayModeProvider.notifier)
                              .showFull(),
                        );
                      }
                      return _moveCardFocus(index, direction);
                    },
                    onClick: () {
                      notifier.cancelHoverPlay();
                      if (isCurrentlyPlaying) {
                        notifier.enterPurePlayback();
                      } else {
                        notifier.playAt(index);
                      }
                    },
                    child: widget.cardContentBuilder(
                      context,
                      video,
                      index,
                      isCurrentlyPlaying,
                    ),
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
