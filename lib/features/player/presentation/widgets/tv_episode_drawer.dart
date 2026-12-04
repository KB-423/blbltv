import 'package:flutter/material.dart';

import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../models/video/video_part_model.dart';

/// 统一的播放器剧集/分P项通用模型
class TvEpisodeItem {
  final int index;
  final String title;
  final String subtitle;
  final String? badge;
  final int? durationSeconds;
  final String? bvid;
  final int? cid;

  const TvEpisodeItem({
    required this.index,
    required this.title,
    required this.subtitle,
    this.badge,
    this.durationSeconds,
    this.bvid,
    this.cid,
  });

  factory TvEpisodeItem.fromPart(VideoPartItem part, int index) {
    return TvEpisodeItem(
      index: index,
      title: 'P${part.page}',
      subtitle: part.part.isNotEmpty ? part.part : 'P${part.page}',
      durationSeconds: part.duration,
      cid: part.cid,
    );
  }
}

/// TV 播放器通用选集/分 P 侧边抽屉
/// 支持：
/// - 普通多 P 视频分集选择
/// - 番剧 / 影视季度集数选择 (含会员标、限免标)
/// - 自动居中定位当前播放集数，挂载首帧即落焦当前正在播放的项目
class TvEpisodeDrawer extends StatefulWidget {
  final String drawerTitle;
  final String? countLabel;
  final List<TvEpisodeItem> episodes;
  final int currentIndex;
  final ValueChanged<int> onSelectEpisode;
  final VoidCallback onClose;

  const TvEpisodeDrawer({
    super.key,
    this.drawerTitle = '选集播放',
    this.countLabel,
    required this.episodes,
    required this.currentIndex,
    required this.onSelectEpisode,
    required this.onClose,
  });

  @override
  State<TvEpisodeDrawer> createState() => _TvEpisodeDrawerState();
}

class _TvEpisodeDrawerState extends State<TvEpisodeDrawer> {
  final Map<int, FocusNode> _episodeFocusNodes = {};
  final ScrollController _scrollController = ScrollController();
  late final TvLazyListState _episodeListState = TvLazyListState(
    controller: _scrollController,
    ownsController: false,
    estimatedItemExtent: 64,
  );
  final FocusNode _drawerRootFocusNode = FocusNode(
    debugLabel: 'TvEpisodeDrawerRoot',
  );

  @override
  void initState() {
    super.initState();
    _initFocusNodes();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focusCurrentEpisode();
    });
  }

  void _initFocusNodes() {
    for (int i = 0; i < widget.episodes.length; i++) {
      _episodeFocusNodes[i] = FocusNode(debugLabel: 'EpisodeItem_$i');
    }
  }

  void _focusCurrentEpisode() {
    final targetNode =
        _episodeFocusNodes[widget.currentIndex] ??
        _episodeFocusNodes.values.firstOrNull;
    targetNode?.requestFocus();
    if (widget.currentIndex > 2 && _scrollController.hasClients) {
      _scrollController.animateTo(
        (widget.currentIndex - 2) * 64.0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void didUpdateWidget(TvEpisodeDrawer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.episodes.length != widget.episodes.length) {
      for (int i = 0; i < widget.episodes.length; i++) {
        _episodeFocusNodes.putIfAbsent(
          i,
          () => FocusNode(debugLabel: 'EpisodeItem_$i'),
        );
      }
    }
  }

  @override
  void dispose() {
    _drawerRootFocusNode.dispose();
    _episodeListState.dispose();
    _scrollController.dispose();
    for (final node in _episodeFocusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return TvFocusScope(
      stableKey: 'modal.player.episodeDrawer',
      modal: true,
      capturesFocus: true,
      child: TvFocusGroup(
        id: TvFocusId.playerEpisodeDrawer,
        enter: TvEnterBehavior.restore,
        horizontalEdge: TvEdgeBehavior.stop,
        onEdge: (direction) {
          if (direction == TraversalDirection.left) {
            widget.onClose();
          }
        },
        child: Container(
          width: 420,
          height: double.infinity,
          decoration: BoxDecoration(
            color: tokens.surfaceRaised.withValues(alpha: 0.96),
            border: BorderDirectional(
              start: BorderSide(color: tokens.hairline),
            ),
          ),
          padding: const EdgeInsetsDirectional.fromSTEB(24, 32, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 抽屉头部标题与关闭按钮
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Text(
                        widget.drawerTitle,
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        widget.countLabel ?? '(${widget.episodes.length})',
                        style: TextStyle(
                          color: tokens.textSecondary,
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  TvIconButton(
                    stableKey: 'player.episodes.close',
                    icon: const Icon(Icons.close_rounded, size: 18),
                    outlined: true,
                    onClick: widget.onClose,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '使用遥控器上下键浏览，按确定键切换',
                style: TextStyle(color: tokens.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 16),

              // 剧集/分 P 列表
              Expanded(
                child: TvFocusGroup(
                  verticalEdge: TvEdgeBehavior.stop,
                  horizontalEdge: TvEdgeBehavior.stop,
                  onEdge: (direction) {
                    if (direction == TraversalDirection.left) {
                      widget.onClose();
                    }
                  },
                  child: TvLazyColumn(
                    state: _episodeListState,
                    focusGroupKey: 'player.episode.list',
                    memoryKey: 'player.episode.list',
                    itemCount: widget.episodes.length,
                    spacing: 8,
                    itemBuilder: (context, index) {
                      final item = widget.episodes[index];
                      final isCurrent = index == widget.currentIndex;
                      final focusNode = _episodeFocusNodes[index];

                      final theme = TvMaterialTheme.of(context);
                      return TvMaterialInteractiveSurface(
                        stableKey: 'player.episode.$index',
                        focusNode: focusNode,
                        autofocus: isCurrent,
                        isEntry: isCurrent,
                        selected: isCurrent,
                        onClick: () {
                          widget.onSelectEpisode(index);
                        },
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        style: TvSurfaceDefaults.colors(theme),
                        child: SizedBox(
                          height: 56,
                          child: Row(
                            children: [
                              // 集数 / P 数编号标签
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: isCurrent
                                      ? tokens.accent
                                      : tokens.glass,
                                  borderRadius: tokens.cardRadius,
                                ),
                                child: Text(
                                  item.title,
                                  style: TextStyle(
                                    color: isCurrent
                                        ? tokens.canvas
                                        : tokens.textSecondary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),

                              // 标题内容
                              Expanded(
                                child: Text(
                                  item.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: isCurrent
                                        ? tokens.accent
                                        : tokens.textPrimary,
                                    fontSize: 14,
                                    fontWeight: isCurrent
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                  ),
                                ),
                              ),

                              // 专属角标 (会员/限免)
                              if (item.badge != null &&
                                  item.badge!.isNotEmpty) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: tokens.accent.withValues(alpha: 0.2),
                                    borderRadius: tokens.cardRadius,
                                    border: Border.all(
                                      color: tokens.accent,
                                      width: 0.8,
                                    ),
                                  ),
                                  child: Text(
                                    item.badge!,
                                    style: TextStyle(
                                      color: tokens.accent,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],

                              // 时长
                              if (item.durationSeconds != null &&
                                  item.durationSeconds! > 0) ...[
                                const SizedBox(width: 8),
                                Text(
                                  Formatters.formatDuration(
                                    item.durationSeconds!,
                                  ),
                                  style: TextStyle(
                                    color: tokens.textMuted,
                                    fontSize: 12,
                                    fontFamily: 'monospace',
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
