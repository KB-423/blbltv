import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../widgets/tv_image.dart';
import '../../../../widgets/tv_status_view.dart';
import '../../data/models/dynamic_comment_model.dart';
import '../../data/models/dynamic_feed_model.dart';
import '../providers/dynamic_detail_provider.dart';

/// 独立全屏动态详情页（文字 / 图文 / 专栏 / 转发非视频动态）。
///
/// 布局与交互：
/// - 左侧（62%）：完整正文、话题、专栏标题、转发原动态、多图画廊（按 OK 进全屏看图左右切换）。
/// - 右侧（38%）：常驻只读评论区（严禁提供回复输入框或回复按钮），支持「最热 / 最新」排序切换、
///   自动分页加载更多、每条主评论内联 2~3 条热门子回复。
/// - 遥控器左右方向键在左内容区与右评论区之间无缝切换焦点；返回键退出回动态列表。
class TvDynamicDetailScreen extends ConsumerStatefulWidget {
  final String dynamicId;
  final DynamicFeedItem? initialItem;

  const TvDynamicDetailScreen({
    super.key,
    required this.dynamicId,
    this.initialItem,
  });

  @override
  ConsumerState<TvDynamicDetailScreen> createState() =>
      _TvDynamicDetailScreenState();
}

class _TvDynamicDetailScreenState extends ConsumerState<TvDynamicDetailScreen> {
  final TvLazyListState _commentListState = TvLazyListState(
    estimatedItemExtent: 148,
  );
  bool _loadMoreScheduled = false;
  Route<void>? _activeLightboxRoute;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(dynamicDetailProvider(widget.dynamicId).notifier)
          .initialize(widget.initialItem);
    });
  }

  @override
  void dispose() {
    final route = _activeLightboxRoute;
    _activeLightboxRoute = null;
    if (route != null && route.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route.isActive) {
          route.navigator?.removeRoute(route);
        }
      });
    }
    _commentListState.dispose();
    super.dispose();
  }

  bool _focusLeftPane() {
    final runtime = TvFocusRuntime.current;
    if (runtime == null) return false;
    if (runtime.focusGroupByKey(
      'dynamic.detail.content',
      direction: TraversalDirection.left,
    )) {
      return true;
    }
    return runtime.focusTargetByKey('dynamic.detail.body');
  }

  bool _focusCommentPane() {
    final runtime = TvFocusRuntime.current;
    if (runtime == null) return false;
    if (runtime.focusGroupByKey(
      'dynamic.detail.comments',
      direction: TraversalDirection.right,
    )) {
      return true;
    }
    if (runtime.focusGroupByKey(
      'dynamic.detail.comment.sort',
      direction: TraversalDirection.right,
    )) {
      return true;
    }
    return runtime.focusTargetByKey('dynamic.comment.sort.hot');
  }

  void _openLightbox(List<DynamicImage> images, int initialIndex) {
    if (images.isEmpty || _activeLightboxRoute != null || !mounted) return;
    var lastIndex = initialIndex;
    late final TvModalOverlayRoute<void> route;
    route = TvDynamicImageLightbox.buildRoute(
      images: images,
      initialIndex: initialIndex,
      onIndexChanged: (idx) => lastIndex = idx,
      onClose: () {
        if (route.isActive) {
          route.navigator?.pop();
        }
      },
    );
    _activeLightboxRoute = route;
    Navigator.of(context).push<void>(route).whenComplete(() {
      if (identical(_activeLightboxRoute, route)) {
        _activeLightboxRoute = null;
      }
      if (!mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        TvFocusRuntime.current?.focusTargetByKey(
          'dynamic.detail.img.$lastIndex',
        );
      });
    });
  }

  void _scheduleLoadMoreComments(DynamicDetailState state) {
    if (_loadMoreScheduled ||
        state.isEnd ||
        state.isLoadingComments ||
        state.isLoadingMoreComments ||
        state.commentError != null) {
      return;
    }
    _loadMoreScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadMoreScheduled = false;
      if (!mounted) return;
      ref
          .read(dynamicDetailProvider(widget.dynamicId).notifier)
          .loadMoreComments();
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final state = ref.watch(dynamicDetailProvider(widget.dynamicId));
    final notifier = ref.read(dynamicDetailProvider(widget.dynamicId).notifier);
    final item = state.item ?? widget.initialItem;

    return TvBackRoot(
      allowNativePopWhenUnhandled: true,
      child: Scaffold(
        backgroundColor: tokens.canvas,
        body: SafeArea(
          child: item == null
              ? (state.detailError != null
                    ? TvErrorView(
                        error: state.detailError!,
                        onRetry: () => notifier.retryComments(),
                      )
                    : const TvLoadingView(message: '正在加载动态详情...'))
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 左侧：完整正文 + 转发内容 + 多图画廊（约 62%）
                    Expanded(
                      flex: 62,
                      child: _DetailContentPane(
                        item: item,
                        onFocusRight: _focusCommentPane,
                        onOpenImage: (index) =>
                            _openLightbox(item.effectiveImages, index),
                      ),
                    ),
                    VerticalDivider(
                      width: 1,
                      thickness: 1,
                      color: tokens.hairline,
                    ),
                    // 右侧：常驻只读评论区（约 38%）
                    Expanded(
                      flex: 38,
                      child: _ReadOnlyCommentPane(
                        state: state,
                        listState: _commentListState,
                        onSelectSort: notifier.switchSort,
                        onRetry: notifier.retryComments,
                        onLoadMore: notifier.loadMoreComments,
                        onNearEnd: () => _scheduleLoadMoreComments(state),
                        onFocusLeft: _focusLeftPane,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _DetailContentPane extends StatefulWidget {
  final DynamicFeedItem item;
  final bool Function() onFocusRight;
  final ValueChanged<int> onOpenImage;

  const _DetailContentPane({
    required this.item,
    required this.onFocusRight,
    required this.onOpenImage,
  });

  @override
  State<_DetailContentPane> createState() => _DetailContentPaneState();
}

class _DetailContentPaneState extends State<_DetailContentPane> {
  bool _bodyFocused = false;

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final item = widget.item;
    final author = item.author;
    final images = item.effectiveImages;
    final forwardedAuthor = item.originalItem?.author ?? item.originalAuthor;
    final forwardedTitle = item.originalItem?.articleTitle ?? '';
    final forwardedDesc = item.originalItem?.description.isNotEmpty == true
        ? item.originalItem!.description
        : item.originalDescription;
    final hasForward =
        forwardedAuthor != null ||
        forwardedTitle.isNotEmpty ||
        forwardedDesc.isNotEmpty;

    final int gridColumns = images.length <= 1
        ? 1
        : (images.length == 2 || images.length == 4 ? 2 : 3);

    return TvFocusGroup(
      stableKey: 'dynamic.detail.content',
      memoryKey: 'dynamic.detail.content',
      enter: TvEnterBehavior.restore,
      horizontalEdge: TvEdgeBehavior.leave,
      verticalEdge: TvEdgeBehavior.stop,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          tokens.pageInset,
          24,
          28,
          tokens.pageInset,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 作者信息栏 + 返回提示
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
                            color: tokens.textSecondary,
                            size: 24,
                          ),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        author?.name.isNotEmpty == true ? author!.name : '动态作者',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: author?.isVip == true
                              ? tokens.accentCool
                              : tokens.textPrimary,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _formatPublishMeta(item, author),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tokens.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.glass,
                    borderRadius: tokens.pillRadius,
                    border: Border.all(color: tokens.hairline),
                  ),
                  child: Text(
                    item.kind.label,
                    style: TextStyle(
                      color: tokens.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '返回退出',
                  style: TextStyle(color: tokens.textMuted, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // 完整正文卡片（唯一 autofocus: true）
            TvFocusable(
              stableKey: 'dynamic.detail.body',
              autofocus: true,
              enableEffects: false,
              onFocusChange: (focused) {
                if (_bodyFocused != focused) {
                  setState(() => _bodyFocused = focused);
                }
              },
              onDirection: (direction) {
                if (direction == TraversalDirection.right) {
                  return widget.onFocusRight();
                }
                return false;
              },
              child: AnimatedContainer(
                duration: resolveTvMotion(context, tokens.motionFast),
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: _bodyFocused
                      ? tokens.surfaceRaised.withValues(alpha: 0.92)
                      : tokens.surface.withValues(alpha: 0.6),
                  borderRadius: tokens.panelRadius,
                  border: Border.all(
                    color: _bodyFocused
                        ? tokens.focusFill.withValues(alpha: 0.72)
                        : tokens.hairline,
                    width: _bodyFocused ? 1.5 : 1.0,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (item.topic.isNotEmpty) ...[
                      Text(
                        '#${item.topic}',
                        style: TextStyle(
                          color: tokens.accentCool,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (item.articleTitle.isNotEmpty) ...[
                      Text(
                        item.articleTitle,
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (item.description.isNotEmpty)
                      Text(
                        item.description,
                        style: TextStyle(
                          color: tokens.textPrimary.withValues(alpha: 0.94),
                          fontSize: 16,
                          height: 1.68,
                        ),
                      )
                    else
                      Text(
                        '这条动态暂无文字正文',
                        style: TextStyle(
                          color: tokens.textMuted,
                          fontSize: 14.5,
                        ),
                      ),
                    if (hasForward) ...[
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: tokens.glass,
                          borderRadius: tokens.cardRadius,
                          border: Border.all(color: tokens.hairline),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (forwardedAuthor?.name.isNotEmpty == true)
                              Text(
                                '@${forwardedAuthor!.name}',
                                style: TextStyle(
                                  color: tokens.accent,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            if (forwardedTitle.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                forwardedTitle,
                                style: TextStyle(
                                  color: tokens.textPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                            if (forwardedDesc.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                forwardedDesc,
                                style: TextStyle(
                                  color: tokens.textSecondary,
                                  fontSize: 14,
                                  height: 1.55,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // 多图画廊（每张图片可按 OK 进入全屏看图左右切换）
            if (images.isNotEmpty) ...[
              const SizedBox(height: 20),
              Row(
                children: [
                  Text(
                    '图片 (${images.length})',
                    style: TextStyle(
                      color: tokens.textSecondary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '按 OK 全屏看图',
                    style: TextStyle(color: tokens.textMuted, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (gridColumns == 1)
                _DetailImageTile(
                  stableKey: 'dynamic.detail.img.0',
                  image: images.first,
                  aspectRatio: 16 / 10,
                  onSelect: () => widget.onOpenImage(0),
                  onRight: widget.onFocusRight,
                )
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: gridColumns,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 4 / 3,
                  ),
                  itemCount: images.length,
                  itemBuilder: (context, index) {
                    final isRightmost =
                        (index % gridColumns == gridColumns - 1) ||
                        index == images.length - 1;
                    return _DetailImageTile(
                      stableKey: 'dynamic.detail.img.$index',
                      image: images[index],
                      aspectRatio: 4 / 3,
                      onSelect: () => widget.onOpenImage(index),
                      onRight: isRightmost ? widget.onFocusRight : null,
                    );
                  },
                ),
            ],

            const SizedBox(height: 22),
            // 底部只读互动计数
            Row(
              children: [
                _StatChip(
                  icon: Icons.thumb_up_alt_outlined,
                  label: Formatters.formatCount(item.likeCount),
                ),
                const SizedBox(width: 18),
                _StatChip(
                  icon: Icons.repeat_rounded,
                  label: Formatters.formatCount(item.forwardCount),
                ),
                const SizedBox(width: 18),
                _StatChip(
                  icon: Icons.chat_bubble_outline_rounded,
                  label: Formatters.formatCount(item.commentCount),
                ),
                const Spacer(),
                Text(
                  '右键查看评论 →',
                  style: TextStyle(color: tokens.textMuted, fontSize: 12),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailImageTile extends StatefulWidget {
  final String stableKey;
  final DynamicImage image;
  final double aspectRatio;
  final VoidCallback onSelect;
  final bool Function()? onRight;

  const _DetailImageTile({
    required this.stableKey,
    required this.image,
    required this.aspectRatio,
    required this.onSelect,
    this.onRight,
  });

  @override
  State<_DetailImageTile> createState() => _DetailImageTileState();
}

class _DetailImageTileState extends State<_DetailImageTile> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return TvFocusable(
      stableKey: widget.stableKey,
      enableEffects: false,
      onFocusChange: (focused) {
        if (_focused != focused) setState(() => _focused = focused);
      },
      onSelect: widget.onSelect,
      onDirection: (direction) {
        if (direction == TraversalDirection.right && widget.onRight != null) {
          return widget.onRight!();
        }
        return false;
      },
      child: AnimatedScale(
        duration: resolveTvMotion(context, tokens.motionFast),
        scale: _focused ? 1.03 : 1.0,
        child: AnimatedContainer(
          duration: resolveTvMotion(context, tokens.motionFast),
          decoration: BoxDecoration(
            borderRadius: tokens.cardRadius,
            border: Border.all(
              color: _focused ? tokens.focusFill : tokens.hairline,
              width: _focused ? 2.5 : 1.0,
            ),
          ),
          child: ClipRRect(
            borderRadius: tokens.cardRadius,
            child: AspectRatio(
              aspectRatio: widget.aspectRatio,
              child: TvImage(imageUrl: widget.image.url, fit: BoxFit.cover),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReadOnlyCommentPane extends StatelessWidget {
  final DynamicDetailState state;
  final TvLazyListState listState;
  final ValueChanged<DynamicCommentSort> onSelectSort;
  final VoidCallback onRetry;
  final VoidCallback onLoadMore;
  final VoidCallback onNearEnd;
  final bool Function() onFocusLeft;

  const _ReadOnlyCommentPane({
    required this.state,
    required this.listState,
    required this.onSelectSort,
    required this.onRetry,
    required this.onLoadMore,
    required this.onNearEnd,
    required this.onFocusLeft,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final totalLabel = state.totalComments > 0
        ? ' (${Formatters.formatCount(state.totalComments)})'
        : '';

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 22, tokens.pageInset - 12, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 评论区头部 + 最热/最新排序切换（纯只读，零回复入口）
          Row(
            children: [
              Text(
                '评论$totalLabel',
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              TvFocusGroup(
                stableKey: 'dynamic.detail.comment.sort',
                horizontalEdge: TvEdgeBehavior.leave,
                verticalEdge: TvEdgeBehavior.leave,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TvButton(
                      stableKey: 'dynamic.comment.sort.hot',
                      variant: TvButtonVariant.outlined,
                      selected: state.sort == DynamicCommentSort.hot,
                      onClick: () => onSelectSort(DynamicCommentSort.hot),
                      onDirection: (direction) {
                        if (direction == TraversalDirection.left) {
                          return onFocusLeft();
                        }
                        return false;
                      },
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      child: const Text('最热', style: TextStyle(fontSize: 12.5)),
                    ),
                    const SizedBox(width: 8),
                    TvButton(
                      stableKey: 'dynamic.comment.sort.latest',
                      variant: TvButtonVariant.outlined,
                      selected: state.sort == DynamicCommentSort.latest,
                      onClick: () => onSelectSort(DynamicCommentSort.latest),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      child: const Text('最新', style: TextStyle(fontSize: 12.5)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // 评论列表主体
          Expanded(
            child: _buildBody(context, tokens),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, TvDesignSystem tokens) {
    if (state.isLoadingComments && state.comments.isEmpty) {
      return const TvLoadingView(message: '正在加载评论...');
    }
    if (state.commentError != null && state.comments.isEmpty) {
      return TvErrorView(error: state.commentError!, onRetry: onRetry);
    }
    if (state.comments.isEmpty) {
      return const TvEmptyView(message: '暂时还没有评论');
    }

    final showFooter = !state.isEnd || state.commentError != null;
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.extentAfter < 360) {
          onNearEnd();
        }
        return false;
      },
      child: TvFocusGroup(
        stableKey: 'dynamic.detail.comments',
        memoryKey: 'dynamic.detail.comments',
        horizontalEdge: TvEdgeBehavior.leave,
        verticalEdge: TvEdgeBehavior.leave,
        child: TvLazyColumn(
          state: listState,
          focusGroupKey: 'dynamic.detail.comments.list',
          memoryKey: 'dynamic.detail.comments.list',
          focusAlignment: TvLazyFocusAlignment.start,
          itemCount: state.comments.length + (showFooter ? 1 : 0),
          spacing: 10,
          contentPadding: EdgeInsets.fromLTRB(2, 4, 4, tokens.pageInset),
          itemBuilder: (context, index) {
            if (index >= state.comments.length) {
              return _CommentFooter(
                isLoading: state.isLoadingMoreComments,
                error: state.commentError,
                onLoadMore: onLoadMore,
                onLeft: onFocusLeft,
              );
            }
            return _CommentCard(
              comment: state.comments[index],
              onLeft: onFocusLeft,
            );
          },
        ),
      ),
    );
  }
}

class _CommentCard extends StatefulWidget {
  final DynamicCommentItem comment;
  final bool Function() onLeft;

  const _CommentCard({
    required this.comment,
    required this.onLeft,
  });

  @override
  State<_CommentCard> createState() => _CommentCardState();
}

class _CommentCardState extends State<_CommentCard> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final theme = TvMaterialTheme.of(context);
    final c = widget.comment;

    return TvMaterialInteractiveSurface(
      stableKey: 'dynamic.comment.${c.rpid}',
      padding: const EdgeInsets.all(14),
      style: TvCardDefaults.style(theme),
      onFocusChange: (focused) {
        if (_focused != focused) setState(() => _focused = focused);
      },
      onDirection: (direction) {
        if (direction == TraversalDirection.left) {
          return widget.onLeft();
        }
        return false;
      },
      onClick: () {},
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipOval(
                child: c.avatar.isNotEmpty
                    ? TvImage(
                        imageUrl: c.avatar,
                        width: 28,
                        height: 28,
                        fit: BoxFit.cover,
                      )
                    : Container(
                        width: 28,
                        height: 28,
                        color: tokens.glassStrong,
                        child: Icon(
                          Icons.person_rounded,
                          size: 16,
                          color: _focused
                              ? tokens.canvas
                              : tokens.textSecondary,
                        ),
                      ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        c.uname.isNotEmpty ? c.uname : '匿名用户',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _focused
                              ? tokens.canvas
                              : (c.isVip
                                    ? tokens.accentCool
                                    : tokens.textPrimary),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (c.isTop) ...[
                      const SizedBox(width: 6),
                      _InlineBadge(
                        text: '置顶',
                        color: tokens.accent,
                        focused: _focused,
                      ),
                    ],
                    if (c.upLiked) ...[
                      const SizedBox(width: 6),
                      _InlineBadge(
                        text: 'UP赞过',
                        color: tokens.warning,
                        focused: _focused,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.thumb_up_alt_outlined,
                size: 13,
                color: _focused
                    ? tokens.canvas.withValues(alpha: 0.72)
                    : tokens.textMuted,
              ),
              const SizedBox(width: 3),
              Text(
                Formatters.formatCount(c.likeCount),
                style: TextStyle(
                  color: _focused
                      ? tokens.canvas.withValues(alpha: 0.72)
                      : tokens.textMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          if (c.timeDesc.isNotEmpty || c.location.isNotEmpty) ...[
            const SizedBox(height: 3),
            Padding(
              padding: const EdgeInsets.only(left: 36),
              child: Text(
                [c.timeDesc, c.location].where((s) => s.isNotEmpty).join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _focused
                      ? tokens.canvas.withValues(alpha: 0.6)
                      : tokens.textMuted,
                  fontSize: 10.5,
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            c.message,
            style: TextStyle(
              color: _focused
                  ? tokens.canvas
                  : tokens.textPrimary.withValues(alpha: 0.92),
              fontSize: 13.5,
              height: 1.48,
            ),
          ),
          if (c.pictures.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final url in c.pictures.take(3))
                  ClipRRect(
                    borderRadius: tokens.cardRadius,
                    child: TvImage(
                      imageUrl: url,
                      width: 72,
                      height: 72,
                      fit: BoxFit.cover,
                    ),
                  ),
              ],
            ),
          ],
          if (c.subReplies.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: _focused
                    ? tokens.canvas.withValues(alpha: 0.08)
                    : tokens.glass,
                borderRadius: tokens.cardRadius,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < c.subReplies.length; i++) ...[
                    if (i > 0) const SizedBox(height: 5),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${c.subReplies[i].uname}: ',
                            style: TextStyle(
                              color: _focused
                                  ? tokens.canvas
                                  : tokens.accentCool,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          TextSpan(
                            text: c.subReplies[i].message,
                            style: TextStyle(
                              color: _focused
                                  ? tokens.canvas.withValues(alpha: 0.88)
                                  : tokens.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, height: 1.4),
                    ),
                  ],
                  if (c.replyCount > c.subReplies.length) ...[
                    const SizedBox(height: 5),
                    Text(
                      '共 ${Formatters.formatCount(c.replyCount)} 条回复',
                      style: TextStyle(
                        color: _focused
                            ? tokens.canvas.withValues(alpha: 0.65)
                            : tokens.textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CommentFooter extends StatelessWidget {
  final bool isLoading;
  final String? error;
  final VoidCallback onLoadMore;
  final bool Function() onLeft;

  const _CommentFooter({
    required this.isLoading,
    required this.error,
    required this.onLoadMore,
    required this.onLeft,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: TvButton(
          stableKey: 'dynamic.comment.loadMore',
          variant: TvButtonVariant.outlined,
          onClick: isLoading ? () {} : onLoadMore,
          onDirection: (direction) {
            if (direction == TraversalDirection.left) return onLeft();
            return false;
          },
          child: Text(
            isLoading
                ? '正在加载更多评论...'
                : (error != null ? '加载失败，按 OK 重试' : '加载更多评论'),
            style: const TextStyle(fontSize: 12.5),
          ),
        ),
      ),
    );
  }
}

class _InlineBadge extends StatelessWidget {
  final String text;
  final Color color;
  final bool focused;

  const _InlineBadge({
    required this.text,
    required this.color,
    required this.focused,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final effective = focused ? tokens.canvas : color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: effective.withValues(alpha: 0.14),
        borderRadius: tokens.cardRadius,
      ),
      child: Text(
        text,
        style: TextStyle(
          color: effective,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _StatChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: tokens.textSecondary),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            color: tokens.textSecondary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

/// 全屏图文看图模态路由：支持遥控器左右键切换图片，返回/确定/菜单关闭。
class TvDynamicImageLightbox extends StatefulWidget {
  final List<DynamicImage> images;
  final int initialIndex;
  final ValueChanged<int>? onIndexChanged;
  final VoidCallback onClose;

  const TvDynamicImageLightbox({
    super.key,
    required this.images,
    required this.initialIndex,
    this.onIndexChanged,
    required this.onClose,
  });

  static TvModalOverlayRoute<void> buildRoute({
    required List<DynamicImage> images,
    required int initialIndex,
    ValueChanged<int>? onIndexChanged,
    required VoidCallback onClose,
  }) {
    return TvModalOverlayRoute<void>(
      scopeKey: 'dynamic.image.lightbox',
      overlayBarrierColor: Colors.black.withValues(alpha: 0.92),
      slideBeginOffset: Offset.zero,
      onMenuClose: onClose,
      settings: const RouteSettings(name: '/dynamics/lightbox'),
      builder: (_) => TvDynamicImageLightbox(
        images: images,
        initialIndex: initialIndex,
        onIndexChanged: onIndexChanged,
        onClose: onClose,
      ),
    );
  }

  @override
  State<TvDynamicImageLightbox> createState() => _TvDynamicImageLightboxState();
}

class _TvDynamicImageLightboxState extends State<TvDynamicImageLightbox> {
  final FocusNode _focusNode = FocusNode(debugLabel: 'DynamicLightboxFocus');
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, widget.images.length - 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _focusNode.canRequestFocus) {
        _focusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _step(int delta) {
    final next = _currentIndex + delta;
    if (next < 0 || next >= widget.images.length) return;
    setState(() => _currentIndex = next);
    widget.onIndexChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final current = widget.images[_currentIndex];

    return TvBackHandler(
      enabled: true,
      onBack: widget.onClose,
      child: TvFocusable(
        stableKey: 'dynamic.lightbox.viewer',
        focusNode: _focusNode,
        autofocus: true,
        enableEffects: false,
        onSelect: widget.onClose,
        onDirection: (direction) {
          if (direction == TraversalDirection.left) {
            _step(-1);
            return true;
          }
          if (direction == TraversalDirection.right) {
            _step(1);
            return true;
          }
          return true;
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: Padding(
                padding: const EdgeInsets.all(36),
                child: TvImage(
                  key: ValueKey('lightbox.img.$_currentIndex'),
                  imageUrl: current.url,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 24,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.surfaceRaised.withValues(alpha: 0.85),
                    borderRadius: tokens.pillRadius,
                    border: Border.all(color: tokens.hairline),
                  ),
                  child: Text(
                    '${_currentIndex + 1} / ${widget.images.length} · 左右切换 · 返回/OK 关闭',
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatPublishMeta(DynamicFeedItem item, DynamicAuthor? author) {
  final pubTime = author?.pubTime ?? '';
  final pubAction = author?.pubAction ?? '';
  if (pubTime.isNotEmpty && pubAction.isNotEmpty) {
    return '$pubTime · $pubAction';
  }
  if (pubTime.isNotEmpty) return pubTime;
  if (pubAction.isNotEmpty) return pubAction;
  return Formatters.formatDateTime(item.publishedAt);
}
