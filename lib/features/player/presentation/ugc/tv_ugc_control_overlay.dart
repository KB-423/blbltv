import 'dart:async';

import 'package:flutter/material.dart';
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
  final VoidCallback onProgressBarOk;
  final VoidCallback onOpenShareQr;
  final ValueChanged<TvUgcRightSheetKind> onOpenRightSheet;
  final VoidCallback onUserInteraction;
  final VoidCallback onCloseOverlay;

  const TvUgcControlOverlay({
    super.key,
    required this.data,
    required this.actions,
    required this.onProgressBarOk,
    required this.onOpenShareQr,
    required this.onOpenRightSheet,
    required this.onUserInteraction,
    required this.onCloseOverlay,
  });

  @override
  ConsumerState<TvUgcControlOverlay> createState() =>
      _TvUgcControlOverlayState();
}

class _TvUgcControlOverlayState extends ConsumerState<TvUgcControlOverlay> {
  static const double _bottomViewportHeight = 252.0;
  static const double _controlBlockHeight = 216.0;
  static const double _cardGroupBlockHeight = 252.0;

  final ScrollController _sectionScrollController = ScrollController();
  final Map<String, TvLazyListState> _groupRowStates = {};
  final FocusNode _progressFocusNode = FocusNode(
    debugLabel: 'UgcProgressBarFocus',
  );
  final Map<int, FocusNode> _groupFirstCardNodes = {};

  /// 0 = 主控区 (Block 0)；1..N = 第 (index - 1) 个推荐卡片组
  int _activeSectionIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _progressFocusNode.canRequestFocus) {
        _progressFocusNode.requestFocus();
      }
    });
  }

  @override
  void didUpdateWidget(TvUgcControlOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data.bvid != widget.data.bvid && _activeSectionIndex != 0) {
      _scrollToSection(0, focusProgress: true);
    }
  }

  @override
  void dispose() {
    _sectionScrollController.dispose();
    _progressFocusNode.dispose();
    for (final state in _groupRowStates.values) {
      state.dispose();
    }
    for (final node in _groupFirstCardNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  TvLazyListState _rowStateFor(String id) {
    return _groupRowStates.putIfAbsent(id, TvLazyListState.new);
  }

  FocusNode _firstCardNodeFor(int sectionIndex) {
    return _groupFirstCardNodes.putIfAbsent(
      sectionIndex,
      () => FocusNode(debugLabel: 'UgcCardGroupFirst.$sectionIndex'),
    );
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
      } else {
        final node = _firstCardNodeFor(clamped);
        if (node.canRequestFocus) {
          node.requestFocus();
        }
      }
    });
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
      if (q.qn == widget.data.currentQn) return q.desc;
    }
    return '${widget.data.currentQn}P';
  }

  @override
  Widget build(BuildContext context) {
    final danmakuEnabled = ref.watch(
      danmakuSettingsProvider.select((s) => s.enabled),
    );
    final groups = widget.data.cardGroups;
    final totalSections = 1 + groups.length;

    return TvFocusScope(
      stableKey: 'ugc.control.overlay',
      modal: true,
      capturesFocus: true,
      child: TvBackHandler(
        enabled: true,
        onBack: _handleBack,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 1. 左上角纯净无装饰 Text（稿件标题 + 当前在线人数）
            Positioned(
              top: 32,
              left: 48,
              right: 48,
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
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          shadows: [
                            Shadow(
                              color: Color(0xB3000000),
                              blurRadius: 8,
                              offset: Offset(0, 1),
                            ),
                          ],
                        ),
                      ),
                    if (widget.data.onlineCount.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        widget.data.onlineCount.contains('人')
                            ? widget.data.onlineCount
                            : '${widget.data.onlineCount} 人正在看',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xD9FFFFFF),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          shadows: [
                            Shadow(
                              color: Color(0xB3000000),
                              blurRadius: 6,
                              offset: Offset(0, 1),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // 2. 底部限高分段 ListView（无外层背景容器，每次只显示一块）
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: _bottomViewportHeight,
              child: ListView.builder(
                controller: _sectionScrollController,
                physics: const NeverScrollableScrollPhysics(),
                cacheExtent: 800,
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
        ),
      ),
    );
  }

  /// Block 0：无背景容器的主控区（互动圆形→胶囊行 + 播放态/进度条 + 功能行/进度时长）
  Widget _buildControlBlock({
    required bool danmakuEnabled,
    required bool hasGroupsBelow,
  }) {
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
                  if (data.hasCollection) ...[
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
                    onLongSelect: () {
                      widget.onUserInteraction();
                      actions.onTriple?.call();
                    },
                  ),
                  const SizedBox(width: 12),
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
                  data.isPlaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _UgcProgressBar(
                  focusNode: _progressFocusNode,
                  position: data.position,
                  duration: data.duration,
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
            downEdge: hasGroupsBelow
                ? TvEdgeBehavior.leave
                : TvEdgeBehavior.stop,
            directionalExits: const {
              TraversalDirection.up: TvFocusRedirect.to('ugc.progress.bar'),
            },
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
                  icon: danmakuEnabled
                      ? Icons.subtitles_rounded
                      : Icons.subtitles_off_rounded,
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
                    '${_formatDuration(data.position)} / ${_formatDuration(data.duration)}',
                    style: const TextStyle(
                      color: Color(0xE6FFFFFF),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      fontFeatures: [FontFeature.tabularFigures()],
                      shadows: [
                        Shadow(
                          color: Color(0xB3000000),
                          blurRadius: 6,
                          offset: Offset(0, 1),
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(48, 10, 48, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              group.title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w700,
                shadows: [
                  Shadow(
                    color: Color(0xB3000000),
                    blurRadius: 6,
                    offset: Offset(0, 1),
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
              itemCount: group.items.length,
              spacing: 16,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 6,
              ),
              focusAlignment: TvLazyFocusAlignment.pivot,
              pivotFraction: 0.2,
              itemBuilder: (context, index) {
                final video = group.items[index];
                return _UgcRecommendCard(
                  groupId: group.id,
                  video: video,
                  focusNode: index == 0
                      ? _firstCardNodeFor(sectionIndex)
                      : null,
                  onDirection: (direction) {
                    widget.onUserInteraction();
                    if (direction == TraversalDirection.up) {
                      _scrollToSection(
                        sectionIndex - 1,
                        focusProgress: sectionIndex == 1,
                      );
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
            ? Colors.white
            : active
            ? tokens.accent.withValues(alpha: 0.85)
            : const Color(0x991E2129);
        final fgColor = focused ? const Color(0xFF14161C) : Colors.white;

        return AnimatedContainer(
          duration: resolveTvMotion(context, tokens.motionFast),
          curve: tokens.enterCurve,
          height: 40,
          constraints: const BoxConstraints(minWidth: 40),
          padding: EdgeInsets.symmetric(horizontal: focused ? 14 : 10),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(999),
          ),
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
                    style: TextStyle(
                      color: fgColor,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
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
  final Duration position;
  final Duration duration;
  final ValueChanged<Duration> onSeekTo;
  final ValueChanged<int> onSeekBySeconds;
  final VoidCallback onSelect;

  const _UgcProgressBar({
    required this.focusNode,
    required this.position,
    required this.duration,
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

  @override
  void dispose() {
    _commitTimer?.cancel();
    super.dispose();
  }

  void _stepSeek(bool forward) {
    final now = DateTime.now();
    final isContinuous =
        _lastStepAt != null && now.difference(_lastStepAt!).inMilliseconds < 420;
    _lastStepAt = now;
    _consecutiveSteps = isContinuous ? (_consecutiveSteps + 1) : 1;

    // 阶梯加速：单按 ±10s，持续长按平滑加速至 ±15s / ±25s
    final stepSec = _consecutiveSteps <= 2
        ? 10
        : _consecutiveSteps <= 6
        ? 15
        : 25;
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
    widget.onSeekTo(nextTarget);

    _commitTimer?.cancel();
    _commitTimer = Timer(const Duration(milliseconds: 520), () {
      if (mounted) {
        setState(() {
          _scrubTarget = null;
          _consecutiveSteps = 0;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final displayPos = _scrubTarget ?? widget.position;
    final totalMs = widget.duration.inMilliseconds;
    final progress = totalMs > 0
        ? (displayPos.inMilliseconds / totalMs).clamp(0.0, 1.0)
        : 0.0;

    return TvFocusable(
      stableKey: 'ugc.progress.bar',
      focusNode: widget.focusNode,
      autofocus: true,
      enableEffects: false,
      focusProperties: const {
        TraversalDirection.up: TvFocusRedirect.to('ugc.action.row'),
        TraversalDirection.down: TvFocusRedirect.to('ugc.function.row'),
      },
      onSelect: widget.onSelect,
      onDirection: (direction) {
        if (direction == TraversalDirection.left) {
          _stepSeek(false);
          return true;
        }
        if (direction == TraversalDirection.right) {
          _stepSeek(true);
          return true;
        }
        return false;
      },
      builder: (context, focused, _) {
        final trackHeight = focused ? 8.0 : 4.5;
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
                        color: focused ? Colors.white : tokens.accent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    Positioned(
                      left: (fillWidth - (focused ? 8 : 5)).clamp(
                        0.0,
                        barWidth > 16 ? barWidth - 16 : 0.0,
                      ),
                      child: AnimatedContainer(
                        duration: resolveTvMotion(context, tokens.motionFast),
                        width: focused ? 16 : 10,
                        height: focused ? 16 : 10,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: focused
                              ? const [
                                  BoxShadow(
                                    color: Color(0x88FFFFFF),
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
            ? Colors.white
            : const Color(0x991E2129);
        final fgColor = focused
            ? const Color(0xFF14161C)
            : active
            ? Colors.white
            : const Color(0xFFD8DEE9);

        return AnimatedContainer(
          duration: resolveTvMotion(context, tokens.motionFast),
          curve: tokens.enterCurve,
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(4),
          ),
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
  final FocusNode? focusNode;
  final TvDirectionCallback onDirection;
  final VoidCallback onSelect;

  const _UgcRecommendCard({
    required this.groupId,
    required this.video,
    this.focusNode,
    required this.onDirection,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return TvFocusable(
      stableKey: 'ugc.rec.$groupId.${video.bvid}',
      focusNode: focusNode,
      enableEffects: false,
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
              color: focused ? Colors.white : const Color(0xCC1A1D24),
              borderRadius: BorderRadius.circular(6),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TvImage(
                    imageUrl: video.pic,
                    width: 240,
                    fit: BoxFit.cover,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        video.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: focused
                              ? const Color(0xFF14161C)
                              : Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        video.owner?.name ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: focused
                              ? const Color(0xFF4B5563)
                              : const Color(0xFF9CA3AF),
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
