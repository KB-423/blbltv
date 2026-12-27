import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/danmaku/danmaku_settings_provider.dart';
import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../models/video/video_item_model.dart';
import '../../../../widgets/tv_image.dart';
import 'tv_ugc_player_contract.dart';
import 'tv_ugc_right_option_stack.dart';

/// UGC 普通投稿视频全功能控制浮层（与具体页面解耦）
///
/// 结构：
/// 1. 左上角纯净无装饰 Text（稿件标题 + 当前在线人数）
/// 2. 底部限高 252px 分段纵向 ListView（无外层背景容器）：
///    - Block 0（主控区）：圆形→胶囊互动行 + 播放态图标/进度条 + 功能行/进度时长；
///      底缘露出 Block 1 推荐视频卡片上边缘约 32px 作为可下滚提示；
///    - Block 1+（卡片组）：相关推荐 / UP主更多作品，每次只展示一行卡片组，
///      滚动进入时 Block 0 整体滚走消失。
class TvUgcControlOverlay extends ConsumerStatefulWidget {
  final TvUgcPlayerData data;
  final TvUgcPlayerActions actions;
  final bool manageOverlayScope;
  final String? initialFocusKey;
  final VoidCallback onProgressBarOk;
  final VoidCallback onOpenShareQr;
  final ValueChanged<TvUgcRightSheetKind> onOpenRightSheet;
  final VoidCallback onUserInteraction;
  final VoidCallback onCloseOverlay;

  const TvUgcControlOverlay({
    super.key,
    required this.data,
    required this.actions,
    this.manageOverlayScope = true,
    this.initialFocusKey,
    required this.onProgressBarOk,
    required this.onOpenShareQr,
    required this.onOpenRightSheet,
    required this.onUserInteraction,
    required this.onCloseOverlay,
  });

  @override
  ConsumerState<TvUgcControlOverlay> createState() => _TvUgcControlOverlayState();
}

class _TvUgcControlOverlayState extends ConsumerState<TvUgcControlOverlay> {
  static const double _bottomViewportHeight = 252.0;
  static const double _controlBlockHeight = 216.0;
  static const double _cardGroupBlockHeight = 252.0;

  final ScrollController _sectionScrollController = ScrollController();
  final Map<String, TvLazyListState> _groupRowStates = {};
  final FocusNode _progressFocusNode = FocusNode(debugLabel: 'UgcProgressBarFocus');

  /// 0 = 主控区 (Block 0)；1..N = 第 (index - 1) 个推荐卡片组
  int _activeSectionIndex = 0;
  Duration? _scrubPreviewPosition;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final restoreKey = widget.initialFocusKey;
      if (restoreKey != null &&
          TvFocusRuntime.current?.focusTargetByKey(restoreKey) == true) {
        return;
      }
      if (_progressFocusNode.canRequestFocus) {
        _progressFocusNode.requestFocus();
      }
    });
  }

  @override
  void didUpdateWidget(TvUgcControlOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data.bvid != widget.data.bvid) {
      for (final group in oldWidget.data.cardGroups) {
        TvFocusRuntime.current?.clearGroupMemory('ugc.group.${group.id}');
      }
      if (_activeSectionIndex != 0) {
        _scrollToSection(0, focusProgress: true);
      }
    }
  }

  @override
  void dispose() {
    _sectionScrollController.dispose();
    _progressFocusNode.dispose();
    for (final state in _groupRowStates.values) {
      state.dispose();
    }
    super.dispose();
  }

  TvLazyListState _rowStateFor(String id) {
    return _groupRowStates.putIfAbsent(id, TvLazyListState.new);
  }

  void _scrollToSection(int targetIndex, {bool focusProgress = false}) {
    final maxSection = widget.data.cardGroups.length;
    final clamped = targetIndex.clamp(0, maxSection);
    if (_activeSectionIndex != clamped) {
      setState(() => _activeSectionIndex = clamped);
    }
    widget.onUserInteraction();

    final targetOffset = clamped == 0
        ? 0.0
        : _controlBlockHeight + (clamped - 1) * _cardGroupBlockHeight;

    if (_sectionScrollController.hasClients) {
      final maxExtent = _sectionScrollController.position.maxScrollExtent;
      _sectionScrollController.animateTo(
        targetOffset.clamp(0.0, maxExtent),
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (clamped == 0) {
        if (focusProgress && _progressFocusNode.canRequestFocus) {
          _progressFocusNode.requestFocus();
        }
        return;
      }
      _focusCardGroupSection(clamped);
    });
  }

  void _focusCardGroupSection(int sectionIndex) {
    final groupIndex = sectionIndex - 1;
    if (groupIndex < 0 || groupIndex >= widget.data.cardGroups.length) return;
    final group = widget.data.cardGroups[groupIndex];
    if (group.items.isEmpty) return;

    // 统一交由底层 TvFocusRuntime + TvLazyListState 完成组级焦点记忆恢复与按需复原
    TvFocusRuntime.current?.focusGroupByKey(
      'ugc.group.${group.id}',
      direction: TraversalDirection.down,
    );
  }

  void _handleBack() {
    if (_activeSectionIndex > 0) {
      _scrollToSection(0, focusProgress: true);
      return;
    }
    widget.onCloseOverlay();
  }

  String _formatDuration(Duration d) {
    final total = d.inSeconds.clamp(0, 359999);
    final h = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final s = total % 60;
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  String _currentQualityLabel() {
    for (final q in widget.data.qualities) {
      if (q.qn == widget.data.currentQn) return q.displayLabel;
    }
    return '${widget.data.currentQn}P';
  }

  @override
  Widget build(BuildContext context) {
    final danmakuEnabled = ref.watch(danmakuSettingsProvider.select((s) => s.enabled));
    final tokens = TvDesignSystem.of(context);
    final groups = widget.data.cardGroups;
    final totalSections = 1 + groups.length;

    final content = Stack(
      fit: StackFit.expand,
      children: [
            // 1. 左上角纯净无装饰 Text（稿件标题 + 当前在线人数），右侧预留右上角头像与时间安全区
            Positioned(
              top: 32,
              left: 48,
              right: 176,
              child: IgnorePointer(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.data.title.isNotEmpty)
                      Text(
                        widget.data.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          shadows: [
                            Shadow(
                              color: tokens.shadow.withValues(alpha: 0.7),
                              blurRadius: 8,
                              offset: const Offset(0, 1),
                            ),
                          ],
                        ),
                      ),
                    if (widget.data.subtitle.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        widget.data.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tokens.textPrimary.withValues(alpha: 0.92),
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          shadows: [
                            Shadow(
                              color: tokens.shadow.withValues(alpha: 0.7),
                              blurRadius: 6,
                              offset: const Offset(0, 1),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (widget.data.onlineCount.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        widget.data.onlineCount.contains('人')
                            ? widget.data.onlineCount
                            : '${widget.data.onlineCount} 人正在看',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tokens.textPrimary.withValues(alpha: 0.85),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          shadows: [
                            Shadow(
                              color: tokens.shadow.withValues(alpha: 0.7),
                              blurRadius: 6,
                              offset: const Offset(0, 1),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (widget.data.isPreview &&
                        widget.data.previewHint.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.warning.withValues(alpha: 0.18),
                          borderRadius: tokens.pillRadius,
                          border: Border.all(
                            color: tokens.warning.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.lock_clock_rounded,
                              size: 14,
                              color: tokens.warning,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                '试看中 · ${widget.data.previewHint}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: tokens.warning,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // 2. 底部限高分段 ListView（底层 TvFocusRuntime + TvLazyListState 原生驱动记忆与复原）
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: _bottomViewportHeight,
              child: ListView.builder(
                controller: _sectionScrollController,
                physics: const NeverScrollableScrollPhysics(),
                scrollCacheExtent: const ScrollCacheExtent.pixels(800),
                padding: EdgeInsets.zero,
                itemCount: totalSections,
                itemBuilder: (context, sectionIndex) {
                  if (sectionIndex == 0) {
                    return SizedBox(
                      height: _controlBlockHeight,
                      child: _buildControlBlock(
                        danmakuEnabled: danmakuEnabled,
                        hasGroupsBelow: groups.isNotEmpty,
                      ),
                    );
                  }
                  final group = groups[sectionIndex - 1];
                  return SizedBox(
                    height: _cardGroupBlockHeight,
                    child: _buildCardGroupBlock(
                      sectionIndex: sectionIndex,
                      group: group,
                      hasNextGroup: sectionIndex < totalSections - 1,
                    ),
                  );
                },
              ),
            ),
          ],
        );

    if (!widget.manageOverlayScope) {
      final isActive = TvOverlaySurface.isActiveOf(context);
      return TvBackHandler(
        enabled: isActive,
        onBack: _handleBack,
        child: content,
      );
    }

    return TvFocusScope(
      stableKey: 'ugc.control.overlay',
      modal: true,
      capturesFocus: true,
      child: TvBackHandler(
        enabled: true,
        onBack: _handleBack,
        child: content,
      ),
    );
  }

  /// Block 0：无背景容器的主控区（互动圆形→胶囊行 + 播放态/进度条 + 功能行/进度时长）
  Widget _buildControlBlock({required bool danmakuEnabled, required bool hasGroupsBelow}) {
    final tokens = TvDesignSystem.of(context);
    final data = widget.data;
    final actions = widget.actions;

    return Padding(
      padding: const EdgeInsets.fromLTRB(48, 8, 48, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          // 第一排：圆形图标 → 获焦展开胶囊按钮（追更、点赞、点踩、投币、收藏、转发、视频详情）
          TvFocusGroup(
            stableKey: 'ugc.action.row',
            horizontalEdge: TvEdgeBehavior.stop,
            verticalEdge: TvEdgeBehavior.leave,
            upEdge: TvEdgeBehavior.stop,
            directionalExits: const {
              TraversalDirection.down: TvFocusRedirect.to('ugc.progress.bar'),
            },
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(
                children: [
                  if (actions.onOpenPurchase != null) ...[
                    _CircleToPillActionButton(
                      stableKey: 'ugc.act.purchase',
                      icon: Icons.shopping_bag_outlined,
                      label: data.purchaseActionLabel.isNotEmpty
                          ? data.purchaseActionLabel
                          : '扫码购买',
                      active: true,
                      onSelect: () {
                        widget.onUserInteraction();
                        actions.onOpenPurchase?.call();
                      },
                    ),
                    const SizedBox(width: 12),
                  ],
                  if (data.hasCollection &&
                      actions.onToggleSubscribeCollection != null) ...[
                    _CircleToPillActionButton(
                      stableKey: 'ugc.act.subscribe',
                      icon: data.hasSubscribeCollection
                          ? Icons.bookmark_added_rounded
                          : Icons.bookmark_add_outlined,
                      label: data.hasSubscribeCollection ? '已追更' : '追更',
                      active: data.hasSubscribeCollection,
                      onSelect: () {
                        widget.onUserInteraction();
                        actions.onToggleSubscribeCollection?.call();
                      },
                    ),
                    const SizedBox(width: 12),
                  ],
                  if (actions.onToggleLike != null) ...[
                    _CircleToPillActionButton(
                      stableKey: 'ugc.act.like',
                      icon: data.hasLike
                          ? Icons.thumb_up_rounded
                          : Icons.thumb_up_outlined,
                      label: data.hasLike ? '已点赞' : '点赞',
                      active: data.hasLike,
                      onSelect: () {
                        widget.onUserInteraction();
                        actions.onToggleLike?.call();
                      },
                      onLongSelect: actions.onTriple != null
                          ? () {
                              widget.onUserInteraction();
                              actions.onTriple?.call();
                            }
                          : null,
                    ),
                    const SizedBox(width: 12),
                  ],
                  if (actions.onToggleDislike != null) ...[
                    _CircleToPillActionButton(
                      stableKey: 'ugc.act.dislike',
                      icon: data.hasDislike
                          ? Icons.thumb_down_rounded
                          : Icons.thumb_down_outlined,
                      label: data.hasDislike ? '已点踩' : '点踩',
                      active: data.hasDislike,
                      onSelect: () {
                        widget.onUserInteraction();
                        actions.onToggleDislike?.call();
                      },
                    ),
                    const SizedBox(width: 12),
                  ],
                  if (actions.onCoin != null) ...[
                    _CircleToPillActionButton(
                      stableKey: 'ugc.act.coin',
                      icon: Icons.monetization_on_outlined,
                      label: data.hasCoin ? '已投币' : '投币',
                      active: data.hasCoin,
                      onSelect: () {
                        widget.onUserInteraction();
                        actions.onCoin?.call();
                      },
                    ),
                    const SizedBox(width: 12),
                  ],
                  if (actions.onToggleFav != null) ...[
                    _CircleToPillActionButton(
                      stableKey: 'ugc.act.fav',
                      icon: data.hasFav
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      label: data.hasFav ? '已收藏' : '收藏',
                      active: data.hasFav,
                      onSelect: () {
                        widget.onUserInteraction();
                        actions.onToggleFav?.call();
                      },
                    ),
                    const SizedBox(width: 12),
                  ],
                  _CircleToPillActionButton(
                    stableKey: 'ugc.act.share',
                    icon: Icons.share_rounded,
                    label: '转发',
                    onSelect: () {
                      widget.onUserInteraction();
                      widget.onOpenShareQr();
                    },
                  ),
                  const SizedBox(width: 12),
                  _CircleToPillActionButton(
                    stableKey: 'ugc.act.detail',
                    icon: Icons.info_outline_rounded,
                    label: '视频详情',
                    onSelect: () {
                      widget.onUserInteraction();
                      widget.onOpenRightSheet(TvUgcRightSheetKind.detail);
                    },
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          // 第二排：左侧不可获焦播放/暂停图标 + 右侧整条进度条（默认首焦）
          Row(
            children: [
              ExcludeFocus(
                child: Icon(
                  data.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _UgcProgressBar(
                  focusNode: _progressFocusNode,
                  expectInitialFocus:
                      widget.initialFocusKey == null ||
                      widget.initialFocusKey == 'ugc.progress.bar',
                  position: data.position,
                  duration: data.duration,
                  onUserInteraction: widget.onUserInteraction,
                  onScrubPreviewChanged: (preview) {
                    if (_scrubPreviewPosition != preview) {
                      setState(() => _scrubPreviewPosition = preview);
                    }
                  },
                  onSeekTo: (target) {
                    widget.onUserInteraction();
                    actions.onSeekTo(target);
                  },
                  onSeekBySeconds: (delta) {
                    widget.onUserInteraction();
                    actions.onSeekBySeconds(delta);
                  },
                  onSelect: widget.onProgressBarOk,
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // 第三排：合集（若有）、弹幕开关、画质、倍速、设置 + 最右侧进度/总时长
          TvFocusGroup(
            stableKey: 'ugc.function.row',
            horizontalEdge: TvEdgeBehavior.stop,
            verticalEdge: TvEdgeBehavior.leave,
            downEdge: hasGroupsBelow ? TvEdgeBehavior.leave : TvEdgeBehavior.stop,
            directionalExits: const {TraversalDirection.up: TvFocusRedirect.to('ugc.progress.bar')},
            child: Row(
              children: [
                if (data.hasCollection) ...[
                  _FunctionChipButton(
                    stableKey: 'ugc.fn.collection',
                    icon: Icons.video_library_outlined,
                    label: '合集',
                    onSelect: () {
                      widget.onUserInteraction();
                      widget.onOpenRightSheet(TvUgcRightSheetKind.collection);
                    },
                    onDown: hasGroupsBelow ? () => _scrollToSection(1) : null,
                  ),
                  const SizedBox(width: 12),
                ],
                _FunctionChipButton(
                  stableKey: 'ugc.fn.danmaku',
                  icon: danmakuEnabled ? Icons.subtitles_rounded : Icons.subtitles_off_rounded,
                  label: danmakuEnabled ? '弹幕开' : '弹幕关',
                  active: danmakuEnabled,
                  onSelect: () {
                    widget.onUserInteraction();
                    ref.read(danmakuSettingsProvider.notifier).toggleEnabled();
                  },
                  onDown: hasGroupsBelow ? () => _scrollToSection(1) : null,
                ),
                const SizedBox(width: 12),
                _FunctionChipButton(
                  stableKey: 'ugc.fn.quality',
                  icon: Icons.high_quality_rounded,
                  label: _currentQualityLabel(),
                  onSelect: () {
                    widget.onUserInteraction();
                    widget.onOpenRightSheet(TvUgcRightSheetKind.quality);
                  },
                  onDown: hasGroupsBelow ? () => _scrollToSection(1) : null,
                ),
                const SizedBox(width: 12),
                _FunctionChipButton(
                  stableKey: 'ugc.fn.speed',
                  icon: Icons.speed_rounded,
                  label: '${data.speed}x',
                  onSelect: () {
                    widget.onUserInteraction();
                    widget.onOpenRightSheet(TvUgcRightSheetKind.speed);
                  },
                  onDown: hasGroupsBelow ? () => _scrollToSection(1) : null,
                ),
                const SizedBox(width: 12),
                _FunctionChipButton(
                  stableKey: 'ugc.fn.settings',
                  icon: Icons.tune_rounded,
                  label: '设置',
                  onSelect: () {
                    widget.onUserInteraction();
                    widget.onOpenRightSheet(TvUgcRightSheetKind.settings);
                  },
                  onDown: hasGroupsBelow ? () => _scrollToSection(1) : null,
                ),
                const Spacer(),
                ExcludeFocus(
                  child: Text(
                    '${_formatDuration(_scrubPreviewPosition ?? data.position)} / ${_formatDuration(data.duration)}',
                    style: TextStyle(
                      color: tokens.textPrimary.withValues(alpha: 0.9),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      shadows: [
                        Shadow(
                          color: tokens.shadow.withValues(alpha: 0.7),
                          blurRadius: 6,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Block 1+：单行推荐视频卡片组（在 Block 0 时底缘露出其上边缘，滚入后整行展示）
  Widget _buildCardGroupBlock({
    required int sectionIndex,
    required TvUgcCardGroup group,
    required bool hasNextGroup,
  }) {
    final tokens = TvDesignSystem.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(48, 10, 48, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              group.title,
              style: TextStyle(
                color: tokens.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
                shadows: [
                  Shadow(
                    color: tokens.shadow.withValues(alpha: 0.7),
                    blurRadius: 6,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: TvLazyRow(
              state: _rowStateFor(group.id),
              focusGroupKey: 'ugc.group.${group.id}',
              memoryKey: 'ugc.group.${group.id}',
              verticalEdge: TvEdgeBehavior.stop,
              itemCount: group.items.length,
              spacing: 16,
              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              focusAlignment: TvLazyFocusAlignment.pivot,
              pivotFraction: 0.2,
              itemBuilder: (context, index) {
                final video = group.items[index];
                return _UgcRecommendCard(
                  groupId: group.id,
                  video: video,
                  onFocusChange: (focused) {
                    if (focused) {
                      widget.onUserInteraction();
                    }
                  },
                  onDirection: (direction) {
                    widget.onUserInteraction();
                    if (direction == TraversalDirection.up) {
                      _scrollToSection(sectionIndex - 1, focusProgress: sectionIndex == 1);
                      return true;
                    }
                    if (direction == TraversalDirection.down) {
                      if (hasNextGroup) {
                        _scrollToSection(sectionIndex + 1);
                      }
                      return true;
                    }
                    return false;
                  },
                  onSelect: () {
                    widget.actions.onSelectVideo(video);
                    widget.onCloseOverlay();
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// 圆形图标按钮：未获焦呈圆形纯图标，获焦平滑展开为胶囊形态（图标 + 文字）
class _CircleToPillActionButton extends StatelessWidget {
  final String stableKey;
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onSelect;
  final VoidCallback? onLongSelect;

  const _CircleToPillActionButton({
    required this.stableKey,
    required this.icon,
    required this.label,
    this.active = false,
    required this.onSelect,
    this.onLongSelect,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return TvFocusable(
      stableKey: stableKey,
      enableEffects: false,
      onSelect: onSelect,
      onLongSelect: onLongSelect,
      builder: (context, focused, _) {
        final bgColor = focused
            ? tokens.focusFill
            : active
            ? tokens.accent.withValues(alpha: 0.85)
            : tokens.surfaceRaised.withValues(alpha: 0.75);
        final fgColor = focused ? tokens.canvas : tokens.textPrimary;

        return AnimatedContainer(
          duration: resolveTvMotion(context, tokens.motionFast),
          curve: tokens.enterCurve,
          height: 40,
          constraints: const BoxConstraints(minWidth: 40),
          padding: EdgeInsets.symmetric(horizontal: focused ? 14 : 10),
          decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(999)),
          child: AnimatedSize(
            duration: resolveTvMotion(context, tokens.motionFast),
            curve: tokens.enterCurve,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 19, color: fgColor),
                if (focused) ...[
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(color: fgColor, fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                ],
              ],
            ),
          ),
        );
      },
      child: const SizedBox.shrink(),
    );
  }
}

/// 进度条组件（默认首焦：支持短按与长按平滑加速快进/快退，OK 隐藏浮层并恢复播放）
class _UgcProgressBar extends StatefulWidget {
  final FocusNode focusNode;
  final bool expectInitialFocus;
  final Duration position;
  final Duration duration;
  final VoidCallback onUserInteraction;
  final ValueChanged<Duration?> onScrubPreviewChanged;
  final ValueChanged<Duration> onSeekTo;
  final ValueChanged<int> onSeekBySeconds;
  final VoidCallback onSelect;

  const _UgcProgressBar({
    required this.focusNode,
    this.expectInitialFocus = true,
    required this.position,
    required this.duration,
    required this.onUserInteraction,
    required this.onScrubPreviewChanged,
    required this.onSeekTo,
    required this.onSeekBySeconds,
    required this.onSelect,
  });

  @override
  State<_UgcProgressBar> createState() => _UgcProgressBarState();
}

class _UgcProgressBarState extends State<_UgcProgressBar> {
  Duration? _scrubTarget;
  DateTime? _lastStepAt;
  int _consecutiveSteps = 0;
  Timer? _commitTimer;
  Timer? _holdDelayTimer;
  Timer? _holdRepeatTimer;
  LogicalKeyboardKey? _heldDirectionKey;
  late bool _awaitingInitialFocus;

  @override
  void initState() {
    super.initState();
    _awaitingInitialFocus = widget.expectInitialFocus;
    widget.focusNode.addListener(_onFocusChanged);
    if (_awaitingInitialFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _awaitingInitialFocus) {
          setState(() => _awaitingInitialFocus = false);
        }
      });
    }
  }

  @override
  void didUpdateWidget(_UgcProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.focusNode, widget.focusNode)) {
      oldWidget.focusNode.removeListener(_onFocusChanged);
      widget.focusNode.addListener(_onFocusChanged);
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocusChanged);
    _cancelHoldTimers();
    _commitTimer?.cancel();
    super.dispose();
  }

  void _onFocusChanged() {
    if (!widget.focusNode.hasPrimaryFocus && _heldDirectionKey != null) {
      _cancelHoldTimers();
    }
  }

  void _cancelHoldTimers() {
    _holdDelayTimer?.cancel();
    _holdDelayTimer = null;
    _holdRepeatTimer?.cancel();
    _holdRepeatTimer = null;
    _heldDirectionKey = null;
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (!widget.focusNode.hasPrimaryFocus) {
      if (_heldDirectionKey != null) {
        _cancelHoldTimers();
      }
      return false;
    }

    final key = event.logicalKey;
    final isLeft = key == LogicalKeyboardKey.arrowLeft;
    final isRight = key == LogicalKeyboardKey.arrowRight;
    if (!isLeft && !isRight) return false;

    if (event is KeyDownEvent) {
      _cancelHoldTimers();
      _heldDirectionKey = key;
      _stepSeek(isRight, deferCommit: false);
      // 兼容不发送系统 KeyRepeatEvent 的遥控器：按住 300ms 后自动以 120ms 间隔持续加速步进
      _holdDelayTimer = Timer(const Duration(milliseconds: 300), () {
        if (!mounted || !widget.focusNode.hasPrimaryFocus || _heldDirectionKey != key) {
          return;
        }
        _holdRepeatTimer = Timer.periodic(const Duration(milliseconds: 120), (_) {
          if (!mounted || !widget.focusNode.hasPrimaryFocus || _heldDirectionKey != key) {
            _cancelHoldTimers();
            return;
          }
          _stepSeek(isRight, deferCommit: true);
        });
      });
      return true;
    }

    if (event is KeyRepeatEvent) {
      // 若系统原生持续发送 KeyRepeatEvent，取消手动定时器防双倍步进，并节流平滑更新预览
      _holdDelayTimer?.cancel();
      _holdDelayTimer = null;
      _holdRepeatTimer?.cancel();
      _holdRepeatTimer = null;
      _heldDirectionKey = key;
      final now = DateTime.now();
      if (_lastStepAt == null || now.difference(_lastStepAt!).inMilliseconds >= 85) {
        _stepSeek(isRight, deferCommit: true);
      }
      return true;
    }

    if (event is KeyUpEvent && _heldDirectionKey == key) {
      _cancelHoldTimers();
      _commitPendingScrub();
      return true;
    }

    return false;
  }

  void _commitPendingScrub() {
    _commitTimer?.cancel();
    _commitTimer = null;
    final target = _scrubTarget;
    if (target != null) {
      widget.onSeekTo(target);
      _commitTimer = Timer(const Duration(milliseconds: 280), () {
        if (mounted) {
          setState(() {
            _scrubTarget = null;
            _consecutiveSteps = 0;
          });
          widget.onScrubPreviewChanged(null);
        }
      });
    } else {
      _consecutiveSteps = 0;
    }
  }

  void _stepSeek(bool forward, {required bool deferCommit}) {
    widget.onUserInteraction();
    final now = DateTime.now();
    final isContinuous = _lastStepAt != null && now.difference(_lastStepAt!).inMilliseconds < 450;
    _lastStepAt = now;
    _consecutiveSteps = isContinuous ? (_consecutiveSteps + 1) : 1;

    // 阶梯加速：单按 ±10s，长按平滑加速至 ±15s / ±25s / ±40s
    final stepSec = _consecutiveSteps <= 2
        ? 10
        : _consecutiveSteps <= 6
        ? 15
        : _consecutiveSteps <= 12
        ? 25
        : 40;
    final delta = forward ? stepSec : -stepSec;

    final totalMs = widget.duration.inMilliseconds;
    if (totalMs <= 0) {
      widget.onSeekBySeconds(delta);
      return;
    }

    final base = _scrubTarget ?? widget.position;
    final nextMs = (base.inMilliseconds + delta * 1000).clamp(0, totalMs);
    final nextTarget = Duration(milliseconds: nextMs);

    setState(() => _scrubTarget = nextTarget);
    widget.onScrubPreviewChanged(nextTarget);

    _commitTimer?.cancel();
    if (!deferCommit) {
      widget.onSeekTo(nextTarget);
      _commitTimer = Timer(const Duration(milliseconds: 450), () {
        if (mounted && _heldDirectionKey == null) {
          setState(() {
            _scrubTarget = null;
            _consecutiveSteps = 0;
          });
          widget.onScrubPreviewChanged(null);
        }
      });
    } else {
      // 长按防抖提交：松手立即提交，若未收到 KeyUp 则 220ms 后自动落盘
      _commitTimer = Timer(const Duration(milliseconds: 220), () {
        if (mounted) {
          _commitPendingScrub();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final displayPos = _scrubTarget ?? widget.position;
    final totalMs = widget.duration.inMilliseconds;
    final progress = totalMs > 0 ? (displayPos.inMilliseconds / totalMs).clamp(0.0, 1.0) : 0.0;

    return TvKeyScope(
      onKeyEvent: _handleKeyEvent,
      child: TvFocusable(
      stableKey: 'ugc.progress.bar',
      focusNode: widget.focusNode,
      autofocus: true,
      enableEffects: false,
      focusProperties: const {
        TraversalDirection.up: TvFocusRedirect.to('ugc.action.row'),
        TraversalDirection.down: TvFocusRedirect.to('ugc.function.row'),
        // 左右方向在进度条内永久锁定，防止长按到 00:00 或片尾时焦点逃逸至其他控件
        TraversalDirection.left: TvFocusRedirect.cancel(),
        TraversalDirection.right: TvFocusRedirect.cancel(),
      },
      onSelect: widget.onSelect,
      onDirection: (direction) {
        // 兜底：若方向事件来自非 HardwareKeyboard 路径（如语义/合成事件），同样交由 _stepSeek 处理
        if (direction == TraversalDirection.left) {
          _stepSeek(false, deferCommit: false);
          return true;
        }
        if (direction == TraversalDirection.right) {
          _stepSeek(true, deferCommit: false);
          return true;
        }
        return false;
      },
      builder: (context, focused, _) {
        final effectiveFocused = focused || _awaitingInitialFocus;
        final trackHeight = effectiveFocused ? 8.0 : 4.5;
        return SizedBox(
          height: 28,
          child: Center(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final barWidth = constraints.maxWidth;
                final fillWidth = (barWidth * progress).clamp(0.0, barWidth);
                return Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.centerLeft,
                  children: [
                    AnimatedContainer(
                      duration: resolveTvMotion(context, tokens.motionFast),
                      height: trackHeight,
                      width: barWidth,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.28),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    AnimatedContainer(
                      duration: resolveTvMotion(context, tokens.motionFast),
                      height: trackHeight,
                      width: fillWidth,
                      decoration: BoxDecoration(
                        color: effectiveFocused ? Colors.white : tokens.accent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    Positioned(
                      left: (fillWidth - (effectiveFocused ? 8 : 5)).clamp(
                        0.0,
                        barWidth > 16 ? barWidth - 16 : 0.0,
                      ),
                      child: AnimatedContainer(
                        duration: resolveTvMotion(context, tokens.motionFast),
                        width: effectiveFocused ? 16 : 10,
                        height: effectiveFocused ? 16 : 10,
                        decoration: BoxDecoration(
                          color: tokens.focusFill,
                          shape: BoxShape.circle,
                          boxShadow: effectiveFocused
                              ? [
                                  BoxShadow(
                                    color: tokens.focusRing.withValues(alpha: 0.55),
                                    blurRadius: 8,
                                  ),
                                ]
                              : null,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
      child: const SizedBox.shrink(),
      ),
    );
  }
}

/// 第三排功能按钮（合集、弹幕、画质、倍速、设置）
class _FunctionChipButton extends StatelessWidget {
  final String stableKey;
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onSelect;
  final VoidCallback? onDown;

  const _FunctionChipButton({
    required this.stableKey,
    required this.icon,
    required this.label,
    this.active = false,
    required this.onSelect,
    this.onDown,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return TvFocusable(
      stableKey: stableKey,
      enableEffects: false,
      onSelect: onSelect,
      onDirection: (direction) {
        if (direction == TraversalDirection.down && onDown != null) {
          onDown!();
          return true;
        }
        return false;
      },
      builder: (context, focused, _) {
        final bgColor = focused
            ? tokens.focusFill
            : tokens.surfaceRaised.withValues(alpha: 0.75);
        final fgColor = focused
            ? tokens.canvas
            : active
            ? tokens.textPrimary
            : tokens.textPrimary.withValues(alpha: 0.86);

        return AnimatedContainer(
          duration: resolveTvMotion(context, tokens.motionFast),
          curve: tokens.enterCurve,
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(4)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: fgColor),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: fgColor,
                  fontSize: 13,
                  fontWeight: focused ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        );
      },
      child: const SizedBox.shrink(),
    );
  }
}

/// 底部推荐卡片组中的视频卡片
class _UgcRecommendCard extends StatelessWidget {
  final String groupId;
  final VideoItemModel video;
  final ValueChanged<bool>? onFocusChange;
  final TvDirectionCallback onDirection;
  final VoidCallback onSelect;

  const _UgcRecommendCard({
    required this.groupId,
    required this.video,
    this.onFocusChange,
    required this.onDirection,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return TvFocusable(
      stableKey: 'ugc.rec.$groupId.${video.bvid}',
      enableEffects: false,
      onFocusChange: onFocusChange,
      onDirection: onDirection,
      onSelect: onSelect,
      builder: (context, focused, _) {
        return AnimatedScale(
          scale: focused ? 1.04 : 1.0,
          duration: resolveTvMotion(context, tokens.motionFast),
          curve: tokens.enterCurve,
          child: Container(
            width: 240,
            decoration: BoxDecoration(
              color: focused
                  ? tokens.focusFill
                  : tokens.surfaceRaised.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(6),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TvImage(imageUrl: video.pic, width: 240, fit: BoxFit.cover),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        video.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: focused ? tokens.canvas : tokens.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        video.owner?.name ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: focused ? tokens.textMuted : tokens.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
      child: const SizedBox.shrink(),
    );
  }
}
