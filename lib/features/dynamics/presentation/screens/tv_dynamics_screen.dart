import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../router/route_paths.dart';
import '../../../../widgets/tv_image.dart';
import '../../../../widgets/tv_scaffold.dart';
import '../../../../widgets/tv_status_view.dart';
import '../../../main/presentation/providers/nav_rail_focus_provider.dart';
import '../../../player/presentation/tv_media_dispatcher.dart';
import '../../../user/presentation/providers/auth_provider.dart';
import '../../data/models/dynamic_feed_model.dart';
import '../providers/dynamics_provider.dart';

/// TV 关注动态页：左侧关注 UP 主筛选栏 + 右侧富媒体动态流。
///
/// 交互契约：
/// - 视频/番剧/直播（含转发视频/番剧/直播）按 OK 直达统一播放器（无评论）。
/// - 文字/图文/专栏/转发非视频按 OK 进入独立全屏详情页（左文图 + 右只读评论）。
/// - 左右方向键在 UP 筛选栏与动态流之间无缝切焦；首项按上键回顶栏「动态」。
class TvDynamicsScreen extends ConsumerStatefulWidget {
  const TvDynamicsScreen({super.key});

  @override
  ConsumerState<TvDynamicsScreen> createState() => _TvDynamicsScreenState();
}

class _TvDynamicsScreenState extends ConsumerState<TvDynamicsScreen> {
  final TvFocusMemoryController _contentFocusMemory = TvFocusMemoryController(
    debugLabel: 'DynamicsContentFocusMemory',
  );
  final TvLazyListState _upRailListState = TvLazyListState(estimatedItemExtent: 64);
  final TvLazyListState _listState = TvLazyListState(estimatedItemExtent: 256);
  final Map<String, FocusNode> _itemFocusNodes = {};
  final FocusNode _loginFocusNode = FocusNode(debugLabel: 'DynamicsLogin');
  final FocusNode _loadMoreFocusNode = FocusNode(debugLabel: 'DynamicsLoadMore');

  NavRailFocusService? _navFocusService;
  Object? _contentFocusRegistration;
  bool _loadMoreScheduled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final service = ref.read(navRailFocusServiceProvider);
      _navFocusService = service;
      _contentFocusRegistration =
          service.registerContentFocusCallback(_restoreContentFocus);
    });
  }

  @override
  void dispose() {
    final registration = _contentFocusRegistration;
    if (registration != null) {
      _navFocusService?.unregisterContentFocusCallback(registration);
    }
    for (final node in _itemFocusNodes.values) {
      node.dispose();
    }
    _loginFocusNode.dispose();
    _loadMoreFocusNode.dispose();
    _upRailListState.dispose();
    _listState.dispose();
    _contentFocusMemory.dispose();
    super.dispose();
  }

  FocusNode _focusNodeFor(DynamicFeedItem item, int index) {
    final identity = item.id.isNotEmpty ? item.id : 'dynamics.item.$index';
    return _itemFocusNodes.putIfAbsent(
      identity,
      () => FocusNode(debugLabel: 'DynamicsCard_$identity'),
    );
  }

  bool _restoreContentFocus() {
    if (_contentFocusMemory.restore()) return true;

    final authState = ref.read(authProvider);
    if (!authState.isLoggedIn && _loginFocusNode.canRequestFocus) {
      _loginFocusNode.requestFocus();
      return _loginFocusNode.hasFocus;
    }

    final feed = ref.read(dynamicsFeedProvider);
    final items = feed.value?.items ?? const <DynamicFeedItem>[];
    if (items.isNotEmpty) {
      final first = _focusNodeFor(items.first, 0);
      if (first.canRequestFocus) {
        first.requestFocus();
        return first.hasFocus;
      }
    }

    return TvFocusCoordinator.instance.focusTo(TvFocusId.regionDynamicsFeed);
  }

  bool _focusUpRail() {
    return TvFocusRuntime.current?.focusGroupByKey(
          'dynamics.up.rail',
          direction: TraversalDirection.left,
        ) ??
        false;
  }

  bool _focusRightFeed() {
    final feed = ref.read(dynamicsFeedProvider).value;
    if (feed != null && feed.items.isNotEmpty) {
      final runtime = TvFocusRuntime.current;
      if (runtime?.focusGroupByKey(
            'dynamics.feed.region',
            direction: TraversalDirection.right,
          ) ==
          true) {
        return true;
      }
      final first = _focusNodeFor(feed.items.first, 0);
      if (first.canRequestFocus) {
        first.requestFocus();
        return first.hasFocus;
      }
    }
    return TvFocusCoordinator.instance.focusTo(TvFocusId.regionDynamicsFeed);
  }

  void _scheduleLoadMore(DynamicsFeedState feed) {
    if (_loadMoreScheduled ||
        !feed.hasMore ||
        feed.isLoadingMore ||
        feed.isSwitchingUp ||
        feed.loadMoreError != null) {
      return;
    }
    _loadMoreScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadMoreScheduled = false;
      if (!mounted) return;
      ref.read(dynamicsFeedProvider.notifier).loadMore();
    });
  }

  void _activateItem(DynamicFeedItem item) {
    if (item.opensVideoPlayer) {
      final video = item.effectiveVideo;
      if (video == null) return;
      if (video.seasonId > 0) {
        TvMediaDispatcher.openPgc(context, video.seasonId);
      } else {
        TvMediaDispatcher.openUgc(context, video.bvid);
      }
      return;
    }
    if (item.opensLivePlayer) {
      final roomId = item.effectiveLive?.roomId ?? 0;
      if (roomId > 0) {
        TvMediaDispatcher.openLive(context, roomId);
      }
      return;
    }
    if (item.id.isNotEmpty) {
      context.push(RoutePaths.dynamicDetailWithId(item.id), extra: item);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final authState = ref.watch(authProvider);

    return TvFocusMemoryBoundary(
      controller: _contentFocusMemory,
      child: TvScaffold(
        body: _animatedBodySwitch(
          context,
          authState.isLoggedIn
              ? _buildLoggedInBody(context)
              : _buildLoginPrompt(context, tokens),
        ),
      ),
    );
  }

  Widget _buildLoggedInBody(BuildContext context) {
    final feedAsync = ref.watch(dynamicsFeedProvider);
    return feedAsync.when(
      loading: () => const TvLoadingView(
        key: ValueKey('dynamics.loading'),
        message: '正在同步关注动态...',
      ),
      error: (error, _) => TvErrorView(
        key: const ValueKey('dynamics.error'),
        error: error.toString(),
        onRetry: () => ref.read(dynamicsFeedProvider.notifier).refresh(),
      ),
      data: (feed) => _buildTwoPane(context, feed),
    );
  }

  Widget _buildTwoPane(BuildContext context, DynamicsFeedState feed) {
    final tokens = TvDesignSystem.of(context);
    final hasTrailingAction = feed.hasMore || feed.loadMoreError != null;
    final selectedUp = feed.selectedHostMid == null
        ? null
        : feed.upList.where((u) => u.mid == feed.selectedHostMid).firstOrNull;
    final headerTitle = selectedUp != null ? '${selectedUp.uname} 的动态' : '全部关注';

    return Row(
      key: const ValueKey('dynamics.feed'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 左侧：关注 UP 主筛选栏
        SizedBox(
          width: 224,
          child: _UpFilterRail(
            listState: _upRailListState,
            upList: feed.upList,
            selectedHostMid: feed.selectedHostMid,
            onSelectUp: (mid) =>
                ref.read(dynamicsFeedProvider.notifier).selectUp(mid),
            onFocusRight: _focusRightFeed,
          ),
        ),
        const SizedBox(width: 14),
        // 右侧：富媒体动态流
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _FeedSummary(
                title: headerTitle,
                count: feed.items.length,
                isSwitchingUp: feed.isSwitchingUp,
              ),
              const SizedBox(height: 12),
              Expanded(
                child: feed.items.isEmpty && !feed.isSwitchingUp
                    ? TvEmptyView(
                        key: const ValueKey('dynamics.empty'),
                        message: selectedUp != null
                            ? '${selectedUp.uname} 暂时没有可展示的动态'
                            : '暂时没有新的关注动态',
                        onRefresh: () =>
                            ref.read(dynamicsFeedProvider.notifier).refresh(),
                      )
                    : NotificationListener<ScrollNotification>(
                        onNotification: (notification) {
                          if (notification.metrics.extentAfter < 420) {
                            _scheduleLoadMore(feed);
                          }
                          return false;
                        },
                        child: TvFocusGroup(
                          id: TvFocusId.regionDynamicsFeed,
                          stableKey: 'dynamics.feed.region',
                          memoryKey: 'dynamics.feed.region',
                          enter: TvEnterBehavior.restore,
                          horizontalEdge: TvEdgeBehavior.leave,
                          verticalEdge: TvEdgeBehavior.leave,
                          child: TvLazyColumn(
                            state: _listState,
                            focusGroupKey: 'dynamics.feed.list',
                            memoryKey: 'dynamics.feed.list',
                            focusAlignment: TvLazyFocusAlignment.start,
                            itemCount:
                                feed.items.length + (hasTrailingAction ? 1 : 0),
                            spacing: 14,
                            cacheExtent: 1400,
                            contentPadding:
                                EdgeInsets.fromLTRB(8, 4, 8, tokens.pageInset),
                            itemBuilder: (context, index) {
                              if (index >= feed.items.length) {
                                return _LoadMoreAction(
                                  focusNode: _loadMoreFocusNode,
                                  feed: feed,
                                  onLoad: () => ref
                                      .read(dynamicsFeedProvider.notifier)
                                      .loadMore(),
                                );
                              }
                              final item = feed.items[index];
                              return _DynamicFeedCard(
                                key: ValueKey('dynamics.card.${item.id}.$index'),
                                item: item,
                                focusNode: _focusNodeFor(item, index),
                                autofocus: false,
                                isFirst: index == 0,
                                onLeftDirection: _focusUpRail,
                                onActivate: () => _activateItem(item),
                              );
                            },
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLoginPrompt(BuildContext context, TvDesignSystem tokens) {
    return Center(
      key: const ValueKey('dynamics.login'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Color.alphaBlend(
              tokens.glassStrong,
              tokens.canvas.withValues(alpha: 0.38),
            ),
            borderRadius: tokens.panelRadius,
            border: Border.all(color: tokens.hairline),
          ),
          child: Padding(
            padding: const EdgeInsets.all(34),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: tokens.accent.withValues(alpha: 0.12),
                    borderRadius: tokens.cardRadius,
                  ),
                  child: const SizedBox(
                    width: 62,
                    height: 62,
                    child: Icon(Icons.dynamic_feed_rounded, size: 30),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  '登录后查看关注动态',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '扫码登录后，这里会汇集你关注的 UP 主最新投稿、图文和直播。',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: tokens.textSecondary,
                    fontSize: 14,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 24),
                TvButton(
                  stableKey: 'dynamics.login.entry',
                  focusNode: _loginFocusNode,
                  autofocus: false,
                  onClick: () => context.push(RoutePaths.login),
                  leading: const Icon(Icons.qr_code_rounded, size: 19),
                  child: const Text('前往扫码登录'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _animatedBodySwitch(BuildContext context, Widget child) {
    final tokens = TvDesignSystem.of(context);
    final duration = resolveTvMotion(context, tokens.motionMedium);
    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: tokens.enterCurve,
      switchOutCurve: tokens.exitCurve,
      transitionBuilder: (child, animation) =>
          FadeTransition(opacity: animation, child: child),
      layoutBuilder: (currentChild, previousChildren) {
        return Stack(
          fit: StackFit.expand,
          children: [
            for (final previous in previousChildren)
              ExcludeFocus(excluding: true, child: previous),
            ?currentChild,
          ],
        );
      },
      child: child,
    );
  }
}

class _UpFilterRail extends StatelessWidget {
  final TvLazyListState listState;
  final List<DynamicUpPortalItem> upList;
  final int? selectedHostMid;
  final ValueChanged<int?> onSelectUp;
  final bool Function() onFocusRight;

  const _UpFilterRail({
    required this.listState,
    required this.upList,
    required this.selectedHostMid,
    required this.onSelectUp,
    required this.onFocusRight,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.surface.withValues(alpha: 0.45),
        borderRadius: tokens.panelRadius,
        border: Border.all(color: tokens.hairline),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: Text(
                '关注 UP',
                style: TextStyle(
                  color: tokens.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: TvFocusGroup(
                stableKey: 'dynamics.up.rail',
                memoryKey: 'dynamics.up.rail',
                horizontalEdge: TvEdgeBehavior.leave,
                verticalEdge: TvEdgeBehavior.leave,
                child: TvLazyColumn(
                  state: listState,
                  focusGroupKey: 'dynamics.up.rail.list',
                  memoryKey: 'dynamics.up.rail.list',
                  focusAlignment: TvLazyFocusAlignment.start,
                  itemCount: upList.length + 1,
                  spacing: 6,
                  contentPadding: EdgeInsets.fromLTRB(4, 4, 4, tokens.pageInset),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return _UpRailItem(
                        stableKey: 'dynamics.up.all',
                        name: '全部关注',
                        face: '',
                        isAll: true,
                        hasUpdate: false,
                        selected: selectedHostMid == null,
                        isFirst: true,
                        onSelect: () => onSelectUp(null),
                        onRight: onFocusRight,
                      );
                    }
                    final up = upList[index - 1];
                    return _UpRailItem(
                      stableKey: 'dynamics.up.${up.mid}',
                      name: up.uname,
                      face: up.face,
                      isAll: false,
                      hasUpdate: up.hasUpdate,
                      selected: selectedHostMid == up.mid,
                      isFirst: false,
                      onSelect: () => onSelectUp(up.mid),
                      onRight: onFocusRight,
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UpRailItem extends StatefulWidget {
  final String stableKey;
  final String name;
  final String face;
  final bool isAll;
  final bool hasUpdate;
  final bool selected;
  final bool isFirst;
  final VoidCallback onSelect;
  final bool Function() onRight;

  const _UpRailItem({
    required this.stableKey,
    required this.name,
    required this.face,
    required this.isAll,
    required this.hasUpdate,
    required this.selected,
    required this.isFirst,
    required this.onSelect,
    required this.onRight,
  });

  @override
  State<_UpRailItem> createState() => _UpRailItemState();
}

class _UpRailItemState extends State<_UpRailItem> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final bgColor = _focused
        ? tokens.focusFill
        : widget.selected
        ? tokens.accent.withValues(alpha: 0.16)
        : Colors.transparent;
    final fgColor = _focused
        ? tokens.canvas
        : widget.selected
        ? tokens.accent
        : tokens.textPrimary;

    return TvFocusable(
      stableKey: widget.stableKey,
      enableEffects: false,
      onFocusChange: (focused) {
        if (_focused != focused) setState(() => _focused = focused);
      },
      onSelect: widget.onSelect,
      onDirection: (direction) {
        if (direction == TraversalDirection.up && widget.isFirst) {
          return TvFocusCoordinator.instance.focusTo(TvFocusId.navDynamics);
        }
        if (direction == TraversalDirection.right) {
          return widget.onRight();
        }
        return false;
      },
      child: AnimatedContainer(
        duration: resolveTvMotion(context, tokens.motionFast),
        curve: tokens.enterCurve,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: tokens.cardRadius,
          border: Border.all(
            color: _focused
                ? tokens.focusFill
                : widget.selected
                ? tokens.accent.withValues(alpha: 0.45)
                : Colors.transparent,
          ),
        ),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                if (widget.isAll)
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _focused
                          ? tokens.canvas.withValues(alpha: 0.14)
                          : tokens.glassStrong,
                    ),
                    child: Icon(
                      Icons.dynamic_feed_rounded,
                      size: 18,
                      color: fgColor,
                    ),
                  )
                else
                  ClipOval(
                    child: widget.face.isNotEmpty
                        ? TvImage(
                            imageUrl: widget.face,
                            width: 34,
                            height: 34,
                            fit: BoxFit.cover,
                          )
                        : Container(
                            width: 34,
                            height: 34,
                            color: tokens.glassStrong,
                            child: Icon(
                              Icons.person_rounded,
                              size: 18,
                              color: fgColor,
                            ),
                          ),
                  ),
                if (widget.hasUpdate && !widget.isAll)
                  Positioned(
                    right: -1,
                    top: -1,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: tokens.accent,
                        border: Border.all(
                          color: _focused ? tokens.focusFill : tokens.canvas,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                widget.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fgColor,
                  fontSize: 13.5,
                  fontWeight: widget.selected || _focused
                      ? FontWeight.w700
                      : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeedSummary extends StatelessWidget {
  final String title;
  final int count;
  final bool isSwitchingUp;

  const _FeedSummary({
    required this.title,
    required this.count,
    required this.isSwitchingUp,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return Row(
      children: [
        Text(
          title,
          style: TextStyle(
            color: tokens.textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 10),
        if (isSwitchingUp)
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(tokens.accent),
            ),
          )
        else
          Text(
            '$count 条已加载',
            style: TextStyle(color: tokens.textMuted, fontSize: 12),
          ),
        const Spacer(),
        Icon(Icons.chevron_left_rounded, color: tokens.textMuted, size: 17),
        const SizedBox(width: 2),
        Text(
          '左键筛选 UP · OK 查看详情或播放',
          style: TextStyle(color: tokens.textMuted, fontSize: 12),
        ),
      ],
    );
  }
}

class _DynamicFeedCard extends StatefulWidget {
  final DynamicFeedItem item;
  final FocusNode focusNode;
  final bool autofocus;
  final bool isFirst;
  final bool Function() onLeftDirection;
  final VoidCallback onActivate;

  const _DynamicFeedCard({
    super.key,
    required this.item,
    required this.focusNode,
    required this.autofocus,
    required this.isFirst,
    required this.onLeftDirection,
    required this.onActivate,
  });

  @override
  State<_DynamicFeedCard> createState() => _DynamicFeedCardState();
}

class _DynamicFeedCardState extends State<_DynamicFeedCard> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final theme = TvMaterialTheme.of(context);
    final item = widget.item;
    final opensVideo = item.opensVideoPlayer;
    final opensLive = item.opensLivePlayer;
    final effectiveVideo = item.effectiveVideo;
    final effectiveLive = item.effectiveLive;
    final images = item.effectiveImages;
    final hasVideoOrLiveMedia =
        (effectiveVideo?.cover.isNotEmpty ?? false) ||
        (effectiveLive?.cover.isNotEmpty ?? false);

    final semantics = [
      item.author?.name ?? '',
      item.articleTitle,
      item.description,
      if (opensVideo) '视频',
      if (opensLive) '直播',
      if (images.isNotEmpty) '${images.length}张图片',
    ].where((part) => part.isNotEmpty).join('，');

    return TvMaterialInteractiveSurface(
      stableKey: 'dynamics.card.${item.id}',
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      padding: const EdgeInsets.all(18),
      style: TvCardDefaults.style(theme),
      semanticLabel: semantics,
      onFocusChange: (focused) {
        if (_focused != focused) setState(() => _focused = focused);
      },
      onDirection: (direction) {
        if (direction == TraversalDirection.up && widget.isFirst) {
          return TvFocusCoordinator.instance.focusTo(TvFocusId.navDynamics);
        }
        if (direction == TraversalDirection.left) {
          return widget.onLeftDirection();
        }
        return false;
      },
      onClick: widget.onActivate,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 760;
          return ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 156),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _DynamicCopy(
                    item: item,
                    focused: _focused,
                    opensVideo: opensVideo,
                    opensLive: opensLive,
                    inlineImages: !hasVideoOrLiveMedia && images.isNotEmpty
                        ? images
                        : const <DynamicImage>[],
                  ),
                ),
                if (hasVideoOrLiveMedia) ...[
                  const SizedBox(width: 20),
                  SizedBox(
                    width: wide ? 268 : 208,
                    child: _VideoOrLivePreview(
                      item: item,
                      video: effectiveVideo,
                      live: effectiveLive,
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DynamicCopy extends StatelessWidget {
  final DynamicFeedItem item;
  final bool focused;
  final bool opensVideo;
  final bool opensLive;
  final List<DynamicImage> inlineImages;

  const _DynamicCopy({
    required this.item,
    required this.focused,
    required this.opensVideo,
    required this.opensLive,
    required this.inlineImages,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final author = item.author;
    final primary = TvInteractiveContent.color(
      context,
      idle: tokens.textPrimary,
      focused: tokens.canvas,
      selected: tokens.textPrimary,
    );
    final secondary = TvInteractiveContent.color(
      context,
      idle: tokens.textSecondary,
      focused: Color.alphaBlend(
        tokens.textMuted.withValues(alpha: 0.58),
        tokens.canvas,
      ),
      selected: tokens.textSecondary,
    );
    final actionColor = TvInteractiveContent.color(
      context,
      idle: _kindColor(item.kind, tokens),
      focused: tokens.canvas,
      selected: _kindColor(item.kind, tokens),
    );
    final bodyText = item.description.isNotEmpty
        ? item.description
        : item.effectiveVideo?.title ?? item.effectiveLive?.title ?? '';
    final actionLabel = opensVideo
        ? 'OK 播放视频'
        : opensLive
        ? 'OK 进入直播'
        : 'OK 查看详情与评论';
    final forwardedAuthor = item.originalItem?.author ?? item.originalAuthor;
    final forwardedDesc = item.originalItem?.description.isNotEmpty == true
        ? item.originalItem!.description
        : item.originalDescription;
    final forwardedVideoTitle = item.originalItem?.video?.title ?? '';
    final showForwardBox =
        forwardedAuthor != null ||
        forwardedDesc.isNotEmpty ||
        forwardedVideoTitle.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 顶部作者信息 + 类型标签
        Row(
          children: [
            ClipOval(
              child: author != null && author.face.isNotEmpty
                  ? TvImage(
                      imageUrl: author.face,
                      width: 38,
                      height: 38,
                      fit: BoxFit.cover,
                    )
                  : Container(
                      width: 38,
                      height: 38,
                      color: tokens.glassStrong,
                      child: Icon(
                        Icons.person_rounded,
                        color: secondary,
                        size: 20,
                      ),
                    ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    author == null || author.name.isEmpty
                        ? '未提供作者信息'
                        : author.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: author?.isVip == true && !focused
                          ? tokens.accentCool
                          : primary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _publishLabel(item, author),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: secondary, fontSize: 11.5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            _KindBadge(kind: item.kind, focused: focused),
          ],
        ),
        const SizedBox(height: 12),
        if (item.topic.isNotEmpty) ...[
          Text(
            '#${item.topic}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: actionColor,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
        ],
        if (item.articleTitle.isNotEmpty) ...[
          Text(
            item.articleTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: primary,
              fontSize: 17,
              fontWeight: FontWeight.w800,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 6),
        ],
        if (bodyText.isNotEmpty)
          Text(
            bodyText,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: primary,
              fontSize: 14.5,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
          ),
        if (showForwardBox) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: focused
                  ? tokens.canvas.withValues(alpha: 0.08)
                  : tokens.glass,
              borderRadius: tokens.cardRadius,
              border: Border.all(
                color: focused
                    ? tokens.canvas.withValues(alpha: 0.18)
                    : tokens.hairline,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (forwardedAuthor?.name.isNotEmpty == true)
                  Text(
                    '@${forwardedAuthor!.name}',
                    style: TextStyle(
                      color: actionColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                if (forwardedVideoTitle.isNotEmpty || forwardedDesc.isNotEmpty)
                  Padding(
                    padding: EdgeInsets.only(
                      top: forwardedAuthor?.name.isNotEmpty == true ? 3 : 0,
                    ),
                    child: Text(
                      forwardedVideoTitle.isNotEmpty
                          ? forwardedVideoTitle
                          : forwardedDesc,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: secondary,
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (inlineImages.isNotEmpty) ...[
          const SizedBox(height: 12),
          _InlineImageStrip(images: inlineImages),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            if (!opensVideo && !opensLive) ...[
              _Metric(
                icon: Icons.chat_bubble_outline_rounded,
                value: item.commentCount,
                color: secondary,
              ),
              const SizedBox(width: 16),
            ],
            _Metric(
              icon: Icons.repeat_rounded,
              value: item.forwardCount,
              color: secondary,
            ),
            const SizedBox(width: 16),
            _Metric(
              icon: Icons.thumb_up_alt_outlined,
              value: item.likeCount,
              color: secondary,
            ),
            const Spacer(),
            Text(
              actionLabel,
              style: TextStyle(
                color: actionColor,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              opensVideo
                  ? Icons.play_circle_outline_rounded
                  : opensLive
                  ? Icons.live_tv_rounded
                  : Icons.open_in_new_rounded,
              color: actionColor,
              size: 18,
            ),
          ],
        ),
      ],
    );
  }
}

class _InlineImageStrip extends StatelessWidget {
  final List<DynamicImage> images;

  const _InlineImageStrip({required this.images});

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    if (images.length == 1) {
      return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320, maxHeight: 180),
        child: AspectRatio(
          aspectRatio: 16 / 10,
          child: ClipRRect(
            borderRadius: tokens.cardRadius,
            child: TvImage(imageUrl: images.first.url, fit: BoxFit.cover),
          ),
        ),
      );
    }

    final displayCount = images.length > 3 ? 3 : images.length;
    final overflowCount = images.length - displayCount;

    return Row(
      children: [
        for (var i = 0; i < displayCount; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: ClipRRect(
                borderRadius: tokens.cardRadius,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    TvImage(imageUrl: images[i].url, fit: BoxFit.cover),
                    if (i == displayCount - 1 && overflowCount > 0)
                      ColoredBox(
                        color: tokens.canvas.withValues(alpha: 0.62),
                        child: Center(
                          child: Text(
                            '+$overflowCount',
                            style: TextStyle(
                              color: tokens.textPrimary,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _VideoOrLivePreview extends StatelessWidget {
  final DynamicFeedItem item;
  final DynamicVideoAttachment? video;
  final DynamicLiveAttachment? live;

  const _VideoOrLivePreview({
    required this.item,
    required this.video,
    required this.live,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final isLive = live != null && live!.roomId > 0 && video == null;
    final coverUrl = video?.cover.isNotEmpty == true
        ? video!.cover
        : (live?.cover ?? '');
    final badge = video?.durationText.isNotEmpty == true
        ? video!.durationText
        : (isLive ? 'LIVE' : '');
    final meta = isLive
        ? (live?.areaName.isNotEmpty == true ? live!.areaName : '')
        : ((video?.playCount ?? 0) > 0
              ? '${Formatters.formatCount(video!.playCount)} 播放'
              : '');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: ClipRRect(
            borderRadius: tokens.cardRadius,
            child: Stack(
              fit: StackFit.expand,
              children: [
                TvImage(imageUrl: coverUrl, fit: BoxFit.cover),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        tokens.canvas.withValues(alpha: 0.78),
                      ],
                      stops: const [0.48, 1],
                    ),
                  ),
                ),
                Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: tokens.canvas.withValues(alpha: 0.62),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: tokens.textPrimary.withValues(alpha: 0.34),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Icon(
                        isLive ? Icons.live_tv_rounded : Icons.play_arrow_rounded,
                        color: tokens.textPrimary,
                        size: 26,
                      ),
                    ),
                  ),
                ),
                if (badge.isNotEmpty)
                  Positioned(
                    right: 8,
                    bottom: 7,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isLive
                            ? tokens.danger
                            : tokens.canvas.withValues(alpha: 0.74),
                        borderRadius: tokens.cardRadius,
                      ),
                      child: Text(
                        badge,
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                if (meta.isNotEmpty)
                  Positioned(
                    left: 8,
                    bottom: 7,
                    child: Text(
                      meta,
                      style: TextStyle(
                        color: tokens.textPrimary.withValues(alpha: 0.92),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if ((video?.title.isNotEmpty ?? false) ||
            (live?.title.isNotEmpty ?? false)) ...[
          const SizedBox(height: 8),
          Text(
            video?.title.isNotEmpty == true ? video!.title : live!.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: TvInteractiveContent.color(
                context,
                idle: tokens.textPrimary,
                focused: tokens.canvas,
                selected: tokens.textPrimary,
              ),
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
        ],
      ],
    );
  }
}

class _KindBadge extends StatelessWidget {
  final DynamicCardKind kind;
  final bool focused;

  const _KindBadge({required this.kind, required this.focused});

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final color = focused ? tokens.canvas : _kindColor(kind, tokens);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: focused
            ? tokens.canvas.withValues(alpha: 0.12)
            : color.withValues(alpha: 0.12),
        borderRadius: tokens.pillRadius,
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        child: Text(
          kind.label,
          style: TextStyle(
            color: color,
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final IconData icon;
  final int value;
  final Color color;

  const _Metric({required this.icon, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 5),
        Text(
          Formatters.formatCount(value),
          style: TextStyle(
            color: color,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _LoadMoreAction extends StatelessWidget {
  final FocusNode focusNode;
  final DynamicsFeedState feed;
  final VoidCallback onLoad;

  const _LoadMoreAction({
    required this.focusNode,
    required this.feed,
    required this.onLoad,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final failed = feed.loadMoreError != null;
    final label = feed.isLoadingMore
        ? '正在加载更早动态...'
        : failed
        ? '加载失败，按 OK 重试'
        : '继续浏览更早动态';
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 18),
      child: Column(
        children: [
          TvButton(
            stableKey: 'dynamics.loadMore',
            focusNode: focusNode,
            variant: TvButtonVariant.outlined,
            onClick: feed.isLoadingMore ? () {} : onLoad,
            leading: feed.isLoadingMore
                ? SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation(tokens.accentCool),
                    ),
                  )
                : Icon(
                    failed
                        ? Icons.refresh_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 19,
                  ),
            child: Text(label),
          ),
          if (failed) ...[
            const SizedBox(height: 8),
            Text(
              feed.loadMoreError!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(color: tokens.danger, fontSize: 11.5),
            ),
          ],
        ],
      ),
    );
  }
}

String _publishLabel(DynamicFeedItem item, DynamicAuthor? author) {
  final pubTime = author?.pubTime ?? '';
  final pubAction = author?.pubAction ?? '';
  if (pubTime.isNotEmpty && pubAction.isNotEmpty) {
    return '$pubTime · $pubAction';
  }
  if (pubTime.isNotEmpty) return pubTime;
  if (pubAction.isNotEmpty) return pubAction;
  return Formatters.formatDateTime(item.publishedAt);
}

Color _kindColor(DynamicCardKind kind, TvDesignSystem tokens) {
  return switch (kind) {
    DynamicCardKind.video => tokens.accent,
    DynamicCardKind.bangumi => tokens.warning,
    DynamicCardKind.live => tokens.danger,
    DynamicCardKind.image => tokens.accentCool,
    DynamicCardKind.article => tokens.warning,
    DynamicCardKind.forward => tokens.success,
    DynamicCardKind.text => tokens.textSecondary,
    DynamicCardKind.unknown => tokens.textMuted,
  };
}
