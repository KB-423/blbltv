import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../router/route_paths.dart';
import '../../../../widgets/tv_image.dart';
import '../../../../widgets/tv_page_header.dart';
import '../../../../widgets/tv_scaffold.dart';
import '../../../../widgets/tv_status_view.dart';
import '../../../main/presentation/providers/nav_rail_focus_provider.dart';
import '../../../user/presentation/providers/auth_provider.dart';
import '../../data/models/dynamic_feed_model.dart';
import '../providers/dynamics_provider.dart';

/// Ten-foot follow feed designed around one decisive vertical reading rhythm.
class TvDynamicsScreen extends ConsumerStatefulWidget {
  const TvDynamicsScreen({super.key});

  @override
  ConsumerState<TvDynamicsScreen> createState() => _TvDynamicsScreenState();
}

class _TvDynamicsScreenState extends ConsumerState<TvDynamicsScreen> {
  final TvFocusMemoryController _contentFocusMemory = TvFocusMemoryController(
    debugLabel: 'DynamicsContentFocusMemory',
  );
  final TvLazyListState _listState = TvLazyListState(estimatedItemExtent: 236);
  final Map<String, FocusNode> _itemFocusNodes = {};
  final FocusNode _loginFocusNode = FocusNode(debugLabel: 'DynamicsLogin');
  final FocusNode _loadMoreFocusNode = FocusNode(
    debugLabel: 'DynamicsLoadMore',
  );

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
      _contentFocusRegistration = service.registerContentFocusCallback(
        _restoreContentFocus,
      );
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

  void _scheduleLoadMore(DynamicsFeedState feed) {
    if (_loadMoreScheduled ||
        !feed.hasMore ||
        feed.isLoadingMore ||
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

  void _openVideo(DynamicFeedItem item) {
    final bvid = item.video?.bvid ?? '';
    if (bvid.isEmpty) return;
    context.push(RoutePaths.playerWithBvid(bvid));
  }

  void _openLive(DynamicFeedItem item) {
    final roomId = item.live?.roomId ?? 0;
    if (roomId <= 0) return;
    context.push(RoutePaths.livePlayerWithRoomId(roomId));
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final authState = ref.watch(authProvider);

    return TvFocusMemoryBoundary(
      controller: _contentFocusMemory,
      child: TvScaffold(
        header: TvPageHeader(
          eyebrow: 'FOLLOWING',
          title: '动态',
          description: authState.isLoggedIn
              ? '关注 UP 主的投稿、图文与直播更新'
              : '登录后查看你关注的人最近分享了什么',
          trailing: const _FollowingBadge(),
        ),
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
      data: (feed) {
        if (feed.items.isEmpty) {
          return TvEmptyView(
            key: const ValueKey('dynamics.empty'),
            message: '暂时没有新的关注动态',
            onRefresh: () => ref.read(dynamicsFeedProvider.notifier).refresh(),
          );
        }
        return _buildFeed(context, feed);
      },
    );
  }

  Widget _buildFeed(BuildContext context, DynamicsFeedState feed) {
    final tokens = TvDesignSystem.of(context);
    final hasTrailingAction = feed.hasMore || feed.loadMoreError != null;
    return Column(
      key: const ValueKey('dynamics.feed'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FeedSummary(feed: feed),
        const SizedBox(height: 14),
        Expanded(
          child: NotificationListener<ScrollNotification>(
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
              horizontalEdge: TvEdgeBehavior.stop,
              verticalEdge: TvEdgeBehavior.leave,
              child: TvLazyColumn(
                state: _listState,
                focusGroupKey: 'dynamics.feed.list',
                memoryKey: 'dynamics.feed.list',
                itemCount: feed.items.length + (hasTrailingAction ? 1 : 0),
                spacing: 12,
                cacheExtent: 1400,
                contentPadding: EdgeInsets.fromLTRB(4, 4, 8, tokens.pageInset),
                itemBuilder: (context, index) {
                  if (index >= feed.items.length) {
                    return _LoadMoreAction(
                      focusNode: _loadMoreFocusNode,
                      feed: feed,
                      onLoad: () =>
                          ref.read(dynamicsFeedProvider.notifier).loadMore(),
                    );
                  }
                  final item = feed.items[index];
                  return _DynamicFeedCard(
                    key: ValueKey('dynamics.card.${item.id}.$index'),
                    item: item,
                    focusNode: _focusNodeFor(item, index),
                    autofocus: index == 0,
                    isFirst: index == 0,
                    onOpenVideo: () => _openVideo(item),
                    onOpenLive: () => _openLive(item),
                  );
                },
              ),
            ),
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
                  autofocus: true,
                  onClick: () => context.go(RoutePaths.user),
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

class _FollowingBadge extends StatelessWidget {
  const _FollowingBadge();

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.glass,
        borderRadius: tokens.pillRadius,
        border: Border.all(color: tokens.hairline),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: tokens.success,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: tokens.success.withValues(alpha: 0.38),
                    blurRadius: 10,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 7),
            Text(
              '关注流',
              style: TextStyle(
                color: tokens.textSecondary,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeedSummary extends StatelessWidget {
  final DynamicsFeedState feed;

  const _FeedSummary({required this.feed});

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return Row(
      children: [
        Text(
          '最新关注',
          style: TextStyle(
            color: tokens.textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 10),
        AnimatedSwitcher(
          duration: resolveTvMotion(context, tokens.motionFast),
          child: Text(
            '${feed.items.length} 条已加载',
            key: ValueKey(feed.items.length),
            style: TextStyle(color: tokens.textMuted, fontSize: 12),
          ),
        ),
        const Spacer(),
        Icon(Icons.keyboard_arrow_down_rounded, color: tokens.textMuted),
        const SizedBox(width: 5),
        Text(
          '向下浏览，OK 展开或播放',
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
  final VoidCallback onOpenVideo;
  final VoidCallback onOpenLive;

  const _DynamicFeedCard({
    super.key,
    required this.item,
    required this.focusNode,
    required this.autofocus,
    required this.isFirst,
    required this.onOpenVideo,
    required this.onOpenLive,
  });

  @override
  State<_DynamicFeedCard> createState() => _DynamicFeedCardState();
}

class _DynamicFeedCardState extends State<_DynamicFeedCard> {
  bool _expanded = false;
  bool _focused = false;

  bool get _opensVideo => widget.item.video?.bvid.isNotEmpty ?? false;

  bool get _opensLive =>
      widget.item.kind == DynamicCardKind.live &&
      (widget.item.live?.roomId ?? 0) > 0;

  void _activate() {
    if (_opensVideo) {
      widget.onOpenVideo();
      return;
    }
    if (_opensLive) {
      widget.onOpenLive();
      return;
    }
    setState(() => _expanded = !_expanded);
  }

  @override
  Widget build(BuildContext context) {
    final theme = TvMaterialTheme.of(context);
    final mediaUrl = _mediaUrl(widget.item);
    final hasMedia = mediaUrl.isNotEmpty;
    final semantics = [
      widget.item.author?.name ?? '',
      widget.item.articleTitle,
      widget.item.description,
      if (_opensVideo) '视频',
      if (_opensLive) '直播',
    ].where((part) => part.isNotEmpty).join('，');

    return TvMaterialInteractiveSurface(
      stableKey: 'dynamics.card.${widget.item.id}',
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      padding: const EdgeInsets.all(18),
      style: TvCardDefaults.style(theme),
      semanticLabel: semantics,
      onFocusChange: (focused) {
        if (_focused != focused) setState(() => _focused = focused);
      },
      onDirection: (direction) {
        if (direction != TraversalDirection.up || !widget.isFirst) {
          return false;
        }
        return TvFocusCoordinator.instance.focusTo(TvFocusId.navDynamics);
      },
      onClick: _activate,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 920;
          return ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 184),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (wide) ...[
                  SizedBox(
                    width: 196,
                    child: _AuthorColumn(item: widget.item, focused: _focused),
                  ),
                  const SizedBox(width: 20),
                ],
                Expanded(
                  child: _DynamicCopy(
                    item: widget.item,
                    expanded: _expanded,
                    focused: _focused,
                    opensVideo: _opensVideo,
                    opensLive: _opensLive,
                    showCompactAuthor: !wide,
                  ),
                ),
                if (hasMedia) ...[
                  const SizedBox(width: 22),
                  SizedBox(
                    width: wide ? 286 : 220,
                    child: _DynamicMediaPreview(item: widget.item),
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

class _AuthorColumn extends StatelessWidget {
  final DynamicFeedItem item;
  final bool focused;

  const _AuthorColumn({required this.item, required this.focused});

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
    final time = _publishLabel(item, author);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            ClipOval(
              child: author != null && author.face.isNotEmpty
                  ? TvImage(
                      imageUrl: author.face,
                      width: 46,
                      height: 46,
                      fit: BoxFit.cover,
                    )
                  : Container(
                      width: 46,
                      height: 46,
                      color: tokens.glassStrong,
                      child: Icon(
                        Icons.person_rounded,
                        color: secondary,
                        size: 23,
                      ),
                    ),
            ),
            const SizedBox(width: 11),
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
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    time,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: secondary,
                      fontSize: 11.5,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        _KindBadge(kind: item.kind, focused: focused),
      ],
    );
  }
}

class _DynamicCopy extends StatelessWidget {
  final DynamicFeedItem item;
  final bool expanded;
  final bool focused;
  final bool opensVideo;
  final bool opensLive;
  final bool showCompactAuthor;

  const _DynamicCopy({
    required this.item,
    required this.expanded,
    required this.focused,
    required this.opensVideo,
    required this.opensLive,
    required this.showCompactAuthor,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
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
        : item.video?.title ?? item.live?.title ?? '';
    final actionLabel = opensVideo
        ? 'OK 播放'
        : opensLive
        ? 'OK 进入直播'
        : expanded
        ? 'OK 收起'
        : 'OK 展开';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showCompactAuthor) ...[
          Text(
            item.author?.name.isNotEmpty == true
                ? item.author!.name
                : '未提供作者信息',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: primary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 7),
        ],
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
          const SizedBox(height: 7),
        ],
        if (item.articleTitle.isNotEmpty) ...[
          Text(
            item.articleTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: primary,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 7),
        ],
        if (bodyText.isNotEmpty)
          AnimatedCrossFade(
            duration: resolveTvMotion(context, tokens.motionMedium),
            firstCurve: tokens.enterCurve,
            secondCurve: tokens.exitCurve,
            sizeCurve: Curves.easeOutCubic,
            crossFadeState: expanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: Text(
              bodyText,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: primary,
                fontSize: 15,
                fontWeight: FontWeight.w500,
                height: 1.58,
              ),
            ),
            secondChild: Text(
              bodyText,
              style: TextStyle(
                color: primary,
                fontSize: 15,
                fontWeight: FontWeight.w500,
                height: 1.58,
              ),
            ),
          )
        else
          Text(
            opensVideo
                ? '分享了一个视频'
                : opensLive
                ? '正在直播'
                : '这条动态没有可展示的正文',
            style: TextStyle(color: secondary, fontSize: 14),
          ),
        if (item.originalDescription.isNotEmpty ||
            item.originalAuthor != null) ...[
          const SizedBox(height: 14),
          AnimatedContainer(
            duration: resolveTvMotion(context, tokens.motionFast),
            padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 14, 10),
            decoration: BoxDecoration(
              color: Color.alphaBlend(tokens.glass, Colors.transparent),
              borderRadius: tokens.cardRadius,
              border: Border.all(
                color: focused
                    ? tokens.canvas.withValues(alpha: 0.18)
                    : tokens.hairline,
              ),
            ),
            child: Text(
              [
                if (item.originalAuthor?.name.isNotEmpty == true)
                  '@${item.originalAuthor!.name}',
                item.originalDescription,
              ].where((part) => part.isNotEmpty).join('  '),
              maxLines: expanded ? 8 : 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: secondary, fontSize: 12.5, height: 1.45),
            ),
          ),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            _Metric(
              icon: Icons.chat_bubble_outline_rounded,
              value: item.commentCount,
              color: secondary,
            ),
            const SizedBox(width: 16),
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
            AnimatedSwitcher(
              duration: resolveTvMotion(context, tokens.motionFast),
              child: Text(
                actionLabel,
                key: ValueKey(actionLabel),
                style: TextStyle(
                  color: actionColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 7),
            Icon(
              opensVideo
                  ? Icons.play_circle_outline_rounded
                  : opensLive
                  ? Icons.live_tv_rounded
                  : expanded
                  ? Icons.unfold_less_rounded
                  : Icons.unfold_more_rounded,
              color: actionColor,
              size: 20,
            ),
          ],
        ),
      ],
    );
  }
}

class _DynamicMediaPreview extends StatelessWidget {
  final DynamicFeedItem item;

  const _DynamicMediaPreview({required this.item});

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final mediaUrl = _mediaUrl(item);
    final badge = item.video?.durationText.isNotEmpty == true
        ? item.video!.durationText
        : item.kind == DynamicCardKind.live
        ? 'LIVE'
        : item.images.length > 1
        ? '${item.images.length} 图'
        : null;
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ClipRRect(
        borderRadius: tokens.cardRadius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            TvImage(imageUrl: mediaUrl, fit: BoxFit.cover),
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
            Positioned(
              left: 12,
              top: 12,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: _kindColor(item.kind, tokens),
                  borderRadius: tokens.pillRadius,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  child: Text(
                    item.kind.label,
                    style: TextStyle(
                      color: tokens.canvas,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
            if (item.kind == DynamicCardKind.video ||
                item.kind == DynamicCardKind.bangumi ||
                item.kind == DynamicCardKind.live)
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
                    padding: const EdgeInsets.all(12),
                    child: Icon(
                      item.kind == DynamicCardKind.live
                          ? Icons.live_tv_rounded
                          : Icons.play_arrow_rounded,
                      color: tokens.textPrimary,
                      size: 28,
                    ),
                  ),
                ),
              ),
            if (badge != null)
              Positioned(
                right: 10,
                bottom: 9,
                child: Text(
                  badge,
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      ),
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

String _mediaUrl(DynamicFeedItem item) {
  if (item.video?.cover.isNotEmpty == true) return item.video!.cover;
  if (item.live?.cover.isNotEmpty == true) return item.live!.cover;
  if (item.images.isNotEmpty) return item.images.first.url;
  return '';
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
