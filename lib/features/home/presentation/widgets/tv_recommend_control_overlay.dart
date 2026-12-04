import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../models/video/play_url_model.dart';
import '../../../../models/video/video_item_model.dart';
import '../../../../widgets/tv_image.dart';
import '../providers/home_provider.dart';
import '../providers/recommend_player_provider.dart';
import '../providers/recommend_player_state.dart';

/// TV 推荐流播放器全功能控制浮层
/// 设计规范：
/// 1. 顶部：视频标题，下方为实时在线观看人数与 UP 主
/// 2. 底部功能栏高度有限（固定 260px，绝不上移挤占播放器画面中心）
/// 3. 点赞栏与进度条为一块（Block 1，默认进度条落焦点）
/// 4. 下方内容（合集、他的作品、相关合集）默认露头提示；
///    当从控制栏向下移动时，下方抽屉平滑滑入并【盖住】点赞栏与进度条，在有限高度内浏览；
///    按返回键时，先收起下方抽屉并恢复显示点赞栏与进度条；再按返回键时关闭浮层；
/// 5. 选择任何视频卡片直接在当前播放器内核切流起播，进入纯享模式，绝不跳新路由；
/// 6. 全量具有 Animated 版本的组件统一使用 Animated 变体。
class TvRecommendControlOverlay extends ConsumerStatefulWidget {
  final VoidCallback onClose;
  final ValueChanged<VideoItemModel>? onSelectVideo;

  const TvRecommendControlOverlay({
    super.key,
    required this.onClose,
    this.onSelectVideo,
  });

  @override
  ConsumerState<TvRecommendControlOverlay> createState() =>
      _TvRecommendControlOverlayState();
}

class _TvRecommendControlOverlayState
    extends ConsumerState<TvRecommendControlOverlay>
    with SingleTickerProviderStateMixin {
  final FocusNode _progressFocusNode = FocusNode(
    debugLabel: 'RecommendProgressBar',
  );
  final FocusNode _peekFocusNode = FocusNode(
    debugLabel: 'RecommendCollectionsPeek',
  );
  final FocusNode _collectionsFocusNode = FocusNode(
    debugLabel: 'RecommendFirstCollectionCard',
  );
  final TvLazyListState _collectionsListState = TvLazyListState();

  // 下方内容抽屉展开状态：展开时向上盖住点赞栏与进度条，保持限高 260px
  bool _isCollectionsExpanded = false;
  int _selectedCategoryIndex = 0;

  // 长按点赞蓄力动效状态
  bool _isLongPressingLike = false;
  double _tripleProgress = 0.0;
  Timer? _tripleTimer;
  DateTime? _tripleStartTime;
  bool _showTripleSuccessHUD = false;

  // 左右 Seek 预览状态
  Duration? _previewSeekTarget;
  Timer? _previewSeekClearTimer;

  // 设置弹窗状态
  bool _showSettingsDialog = false;
  bool _showQualityDialog = false;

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
  void dispose() {
    _tripleTimer?.cancel();
    _previewSeekClearTimer?.cancel();
    _progressFocusNode.dispose();
    _peekFocusNode.dispose();
    _collectionsFocusNode.dispose();
    _collectionsListState.dispose();
    super.dispose();
  }

  void _expandCollections() {
    setState(() {
      _isCollectionsExpanded = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _collectionsFocusNode.canRequestFocus) {
        _collectionsFocusNode.requestFocus();
      }
    });
  }

  void _collapseCollections() {
    setState(() {
      _isCollectionsExpanded = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _progressFocusNode.canRequestFocus) {
        _progressFocusNode.requestFocus();
      }
    });
  }

  void _startTriplePress(RecommendPlayerNotifier notifier) {
    _tripleTimer?.cancel();
    _tripleStartTime = DateTime.now();
    _isLongPressingLike = true;
    _tripleProgress = 0.0;
    setState(() {});

    _tripleTimer = Timer.periodic(const Duration(milliseconds: 30), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final elapsed = DateTime.now()
          .difference(_tripleStartTime!)
          .inMilliseconds;
      final progress = (elapsed / 1500.0).clamp(0.0, 1.0);
      setState(() {
        _tripleProgress = progress;
      });

      if (progress >= 1.0) {
        timer.cancel();
        _tripleTimer = null;
        _isLongPressingLike = false;
        notifier.doTriple();
        _triggerTripleSuccess();
      }
    });
  }

  void _finishTriplePress(RecommendPlayerNotifier notifier) {
    if (_tripleProgress < 1.0 && _isLongPressingLike) {
      notifier.toggleLike();
    }
    _tripleTimer?.cancel();
    _tripleTimer = null;
    setState(() {
      _isLongPressingLike = false;
      _tripleProgress = 0.0;
    });
  }

  void _triggerTripleSuccess() {
    setState(() {
      _showTripleSuccessHUD = true;
    });
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() {
          _showTripleSuccessHUD = false;
        });
      }
    });
  }

  void _onSeekRelative(
    int seconds,
    RecommendPlayerNotifier notifier,
    RecommendPlayerState state,
  ) {
    final cur = _previewSeekTarget ?? state.position;
    final maxDur = state.duration;
    final target = cur + Duration(seconds: seconds);
    final safeTarget = target < Duration.zero
        ? Duration.zero
        : (maxDur > Duration.zero && target > maxDur ? maxDur : target);

    setState(() {
      _previewSeekTarget = safeTarget;
    });

    _previewSeekClearTimer?.cancel();
    _previewSeekClearTimer = Timer(const Duration(milliseconds: 350), () {
      if (mounted && _previewSeekTarget != null) {
        notifier.seekTo(_previewSeekTarget!);
        setState(() {
          _previewSeekTarget = null;
        });
      }
    });
  }

  void _handleBack() {
    if (_showQualityDialog) {
      setState(() => _showQualityDialog = false);
      _progressFocusNode.requestFocus();
      return;
    }
    if (_showSettingsDialog) {
      setState(() => _showSettingsDialog = false);
      _progressFocusNode.requestFocus();
      return;
    }
    // "点击返回时，先显示被隐藏的组件"
    if (_isCollectionsExpanded) {
      _collapseCollections();
      return;
    }
    // "再返回时，回到顶上的分类选择，同时下边保留焦点记忆"
    widget.onClose();
  }

  List<_CollectionCategory> _getCategories(RecommendPlayerState state) {
    final list = <_CollectionCategory>[];
    if (state.ugcSeason != null && state.ugcSeason!.items.isNotEmpty) {
      list.add(
        _CollectionCategory(
          label: '合集 · ${state.ugcSeason!.title}',
          items: state.ugcSeason!.items,
        ),
      );
    }
    if (state.upWorks.isNotEmpty) {
      list.add(
        _CollectionCategory(
          label: 'UP主作品 (${state.upWorks.length})',
          items: state.upWorks,
        ),
      );
    }
    if (state.relatedVideos.isNotEmpty) {
      list.add(
        _CollectionCategory(
          label: '相关推荐 (${state.relatedVideos.length})',
          items: state.relatedVideos,
        ),
      );
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final playerState = ref.watch(recommendPlayerProvider);
    final feedState = ref.watch(homeFeedProvider);
    final notifier = ref.read(recommendPlayerProvider.notifier);
    final videos = feedState.videos;

    final currentVideo = playerState.currentVideo ?? videos.firstOrNull;

    final title = currentVideo?.title ?? '推荐视频';
    final onlineCount = playerState.onlineCount.isNotEmpty
        ? '${playerState.onlineCount} 正在看'
        : '实时观看中';

    final categories = _getCategories(playerState);

    return TvFocusScope(
      stableKey: 'modal.recommend.controls',
      modal: true,
      capturesFocus: true,
      child: TvBackHandler(
        enabled: true,
        onBack: _handleBack,
        child: Shortcuts(
          shortcuts: const {
            SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
            SingleActivator(LogicalKeyboardKey.goBack): DismissIntent(),
          },
          child: Actions(
            actions: {
              DismissIntent: CallbackAction<DismissIntent>(
                onInvoke: (_) {
                  _handleBack();
                  return null;
                },
              ),
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                // 背景渐变遮罩 (深邃微光电影感)
                Positioned.fill(
                  child: AnimatedContainer(
                    duration: resolveTvMotion(context, tokens.motionSlow),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          tokens.canvas.withValues(alpha: 0.86),
                          Colors.transparent,
                          tokens.canvas.withValues(alpha: 0.68),
                          tokens.canvas.withValues(alpha: 0.96),
                        ],
                        stops: const [0.0, 0.25, 0.60, 1.0],
                      ),
                    ),
                  ),
                ),

                // ================= 顶部信息：标题与观看人数 =================
                Positioned(
                  top: 36,
                  left: tokens.pageInset,
                  right: tokens.pageInset,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          AnimatedContainer(
                            duration: resolveTvMotion(
                              context,
                              tokens.motionFast,
                            ),
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: tokens.success,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            onlineCount,
                            style: TextStyle(
                              color: tokens.textSecondary,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(width: 20),
                          if (currentVideo?.owner != null) ...[
                            Icon(
                              Icons.person_pin_rounded,
                              size: 16,
                              color: tokens.accent,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              currentVideo!.owner!.name,
                              style: TextStyle(
                                color: tokens.textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),

                // ================= 底部限高容器 (260px，绝不上移侵占视频中央) =================
                Positioned(
                  left: tokens.pageInset,
                  right: tokens.pageInset,
                  bottom: 24,
                  height: 260,
                  child: ExcludeFocus(
                    excluding: _showQualityDialog || _showSettingsDialog,
                    child: TvFocusGroup(
                      id: TvFocusId.playerControls,
                      horizontalEdge: TvEdgeBehavior.stop,
                      verticalEdge: TvEdgeBehavior.stop,
                      child: ClipRRect(
                        borderRadius: tokens.panelRadius,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            // Layer 1: 点赞栏 + 进度条 + 快捷设置 + 露头提示
                            AnimatedPositioned(
                              duration: resolveTvMotion(
                                context,
                                tokens.motionSlow,
                              ),
                              curve: tokens.enterCurve,
                              top: _isCollectionsExpanded ? -270 : 0,
                              left: 0,
                              right: 0,
                              height: 260,
                              child: AnimatedOpacity(
                                duration: resolveTvMotion(
                                  context,
                                  tokens.motionMedium,
                                ),
                                curve: tokens.enterCurve,
                                opacity: _isCollectionsExpanded ? 0.0 : 1.0,
                                child: ExcludeFocus(
                                  excluding: _isCollectionsExpanded,
                                  child: _buildControlsBlock(
                                    context,
                                    playerState,
                                    notifier,
                                    categories,
                                  ),
                                ),
                              ),
                            ),

                            // Layer 2: 下方内容抽屉 (上拉时完全盖住 Block 1，保持限高 260px)
                            AnimatedPositioned(
                              duration: resolveTvMotion(
                                context,
                                tokens.motionSlow,
                              ),
                              curve: tokens.enterCurve,
                              top: _isCollectionsExpanded ? 0 : 270,
                              left: 0,
                              right: 0,
                              height: 260,
                              child: AnimatedOpacity(
                                duration: resolveTvMotion(
                                  context,
                                  tokens.motionMedium,
                                ),
                                curve: tokens.enterCurve,
                                opacity: _isCollectionsExpanded ? 1.0 : 0.0,
                                child: ExcludeFocus(
                                  excluding: !_isCollectionsExpanded,
                                  child: _buildCollectionsBlock(
                                    context,
                                    playerState,
                                    categories,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // 三连成功金色 HUD 动效
                if (_showTripleSuccessHUD)
                  Center(
                    child: AnimatedScale(
                      scale: _showTripleSuccessHUD ? 1.0 : 0.8,
                      duration: resolveTvMotion(context, tokens.motionMedium),
                      curve: tokens.enterCurve,
                      child: AnimatedContainer(
                        duration: resolveTvMotion(context, tokens.motionMedium),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 28,
                          vertical: 18,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.surfaceRaised.withValues(alpha: 0.94),
                          borderRadius: tokens.panelRadius,
                          border: Border.all(color: tokens.warning, width: 2.0),
                          boxShadow: [
                            BoxShadow(
                              color: tokens.warning.withValues(alpha: 0.36),
                              blurRadius: 36,
                              spreadRadius: 4,
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.auto_awesome_rounded,
                              color: tokens.warning,
                              size: 32,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              '一键三连成功！',
                              style: TextStyle(
                                color: tokens.warning,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                // 画质选择弹层
                if (_showQualityDialog)
                  _QualityDialog(
                    qualities: playerState.qualities,
                    currentQn: playerState.currentQn,
                    onSelect: (qn) {
                      notifier.changeQuality(qn);
                      setState(() {
                        _showQualityDialog = false;
                      });
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted && _progressFocusNode.canRequestFocus) {
                          _progressFocusNode.requestFocus();
                        }
                      });
                    },
                    onClose: () {
                      setState(() => _showQualityDialog = false);
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted && _progressFocusNode.canRequestFocus) {
                          _progressFocusNode.requestFocus();
                        }
                      });
                    },
                  ),

                // 设置弹层 (连播/单曲循环、弹幕参数)
                if (_showSettingsDialog)
                  _SettingsDialog(
                    playMode: playerState.playMode,
                    danmakuSize: playerState.danmakuSize,
                    danmakuSpeed: playerState.danmakuSpeed,
                    danmakuArea: playerState.danmakuArea,
                    onSelectPlayMode: notifier.setPlayMode,
                    onSelectDanmakuSize: notifier.setDanmakuSize,
                    onSelectDanmakuSpeed: notifier.setDanmakuSpeed,
                    onSelectDanmakuArea: notifier.setDanmakuArea,
                    onClose: () {
                      setState(() => _showSettingsDialog = false);
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted && _progressFocusNode.canRequestFocus) {
                          _progressFocusNode.requestFocus();
                        }
                      });
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 构建 Block 1 (点赞栏、进度条、快捷设置、合集露头条)
  Widget _buildControlsBlock(
    BuildContext context,
    RecommendPlayerState playerState,
    RecommendPlayerNotifier notifier,
    List<_CollectionCategory> categories,
  ) {
    final tokens = TvDesignSystem.of(context);
    return AnimatedContainer(
      duration: resolveTvMotion(context, tokens.motionFast),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: tokens.surface.withValues(alpha: 0.84),
        borderRadius: tokens.panelRadius,
        border: Border.all(color: tokens.hairline, width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 第一行：点赞（长按三连）、点踩、投币、收藏
          TvFocusGroup(
            horizontalEdge: TvEdgeBehavior.stop,
            verticalEdge: TvEdgeBehavior.leave,
            child: Row(
              children: [
                _LikeActionItem(
                  hasLike: playerState.hasLike,
                  isLongPressing: _isLongPressingLike,
                  progress: _tripleProgress,
                  onStartPress: () => _startTriplePress(notifier),
                  onFinishPress: () => _finishTriplePress(notifier),
                ),
                const SizedBox(width: 16),
                _SimpleActionItem(
                  icon: Icons.thumb_down_rounded,
                  activeIcon: Icons.thumb_down_alt_rounded,
                  label: '点踩',
                  isActive: playerState.hasDislike,
                  onSelect: notifier.toggleDislike,
                ),
                const SizedBox(width: 16),
                _SimpleActionItem(
                  icon: Icons.monetization_on_outlined,
                  activeIcon: Icons.monetization_on_rounded,
                  label: '投币',
                  isActive: playerState.hasCoin,
                  onSelect: () => notifier.addCoin(multiply: 1),
                ),
                const SizedBox(width: 16),
                _SimpleActionItem(
                  icon: Icons.star_border_rounded,
                  activeIcon: Icons.star_rounded,
                  label: '收藏',
                  isActive: playerState.hasFav,
                  onSelect: notifier.toggleFavorite,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // 第二行：播放进度条 (获得默认初始焦点)
          TvFocusGroup(
            horizontalEdge: TvEdgeBehavior.stop,
            verticalEdge: TvEdgeBehavior.leave,
            child: _ProgressBarItem(
              focusNode: _progressFocusNode,
              position: _previewSeekTarget ?? playerState.position,
              duration: playerState.duration,
              isPlaying: playerState.isPlaying,
              isBuffering: playerState.isBuffering,
              onTogglePlay: notifier.togglePlay,
              onSeekRelative: (secs) =>
                  _onSeekRelative(secs, notifier, playerState),
            ),
          ),
          const SizedBox(height: 10),

          // 第三行：快捷设置 (弹幕、画质、倍速、设置)
          TvFocusGroup(
            horizontalEdge: TvEdgeBehavior.stop,
            verticalEdge: TvEdgeBehavior.leave,
            child: Row(
              children: [
                _QuickSettingItem(
                  icon: playerState.danmakuEnabled
                      ? Icons.subtitles_rounded
                      : Icons.subtitles_off_rounded,
                  label: playerState.danmakuEnabled ? '弹幕: 开' : '弹幕: 关',
                  isActive: playerState.danmakuEnabled,
                  onSelect: notifier.toggleDanmaku,
                ),
                const SizedBox(width: 12),
                _QuickSettingItem(
                  icon: Icons.high_quality_rounded,
                  label: _formatQualityLabel(playerState.currentQn),
                  isActive: false,
                  onSelect: () => setState(() => _showQualityDialog = true),
                ),
                const SizedBox(width: 12),
                _QuickSettingItem(
                  icon: Icons.speed_rounded,
                  label: '${playerState.speed}x',
                  isActive: playerState.speed != 1.0,
                  onSelect: () {
                    final speeds = [0.75, 1.0, 1.25, 1.5, 2.0];
                    final curIdx = speeds.indexOf(playerState.speed);
                    final next = speeds[(curIdx + 1) % speeds.length];
                    notifier.changeSpeed(next);
                  },
                ),
                const SizedBox(width: 12),
                _QuickSettingItem(
                  icon: Icons.tune_rounded,
                  label: '设置',
                  isActive: false,
                  onSelect: () => setState(() => _showSettingsDialog = true),
                ),
              ],
            ),
          ),
          if (categories.isNotEmpty) ...[
            const SizedBox(height: 8),
            // 第四行露头提示：提示下方有内容，按OK或向下展开
            TvFocusGroup(
              horizontalEdge: TvEdgeBehavior.stop,
              verticalEdge: TvEdgeBehavior.leave,
              child: _CollectionsPeekBar(
                categories: categories,
                focusNode: _peekFocusNode,
                onExpand: _expandCollections,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 构建 Block 2 (合集、作品、相关推荐抽屉)
  /// 当展开时向上滑动，完全盖住点赞栏与进度条，限高 260px
  Widget _buildCollectionsBlock(
    BuildContext context,
    RecommendPlayerState playerState,
    List<_CollectionCategory> categories,
  ) {
    final tokens = TvDesignSystem.of(context);
    if (categories.isEmpty) {
      return const SizedBox.shrink();
    }

    final safeCatIndex = _selectedCategoryIndex.clamp(0, categories.length - 1);
    final currentCat = categories[safeCatIndex];

    return AnimatedContainer(
      duration: resolveTvMotion(context, tokens.motionFast),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: tokens.surfaceRaised.withValues(alpha: 0.96),
        borderRadius: tokens.panelRadius,
        border: Border.all(color: tokens.hairline, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 顶部行：分类 Tab 栏与收起按钮
          TvFocusGroup(
            horizontalEdge: TvEdgeBehavior.stop,
            verticalEdge: TvEdgeBehavior.leave,
            child: Row(
              children: [
                ...categories.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final cat = entry.value;
                  final isSelected = idx == safeCatIndex;
                  return Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: TvButton(
                      stableKey: 'recommend.collections.category.$idx',
                      variant: TvButtonVariant.text,
                      selected: isSelected,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      onClick: () {
                        setState(() {
                          _selectedCategoryIndex = idx;
                        });
                      },
                      child: Text(cat.label),
                    ),
                  );
                }),
                const Spacer(),
                // 收起按钮：返回上方控制条
                TvButton(
                  stableKey: 'recommend.collections.collapse',
                  variant: TvButtonVariant.text,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  onClick: _collapseCollections,
                  leading: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                  ),
                  child: const Text('收起 (返回键)'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // 下方横向卡片列表
          Expanded(
            child: TvFocusGroup(
              horizontalEdge: TvEdgeBehavior.stop,
              verticalEdge: TvEdgeBehavior.leave,
              child: TvLazyRow(
                state: _collectionsListState,
                focusGroupKey: 'recommend.collections.list',
                memoryKey: 'recommend.collections.list',
                itemCount: currentCat.items.length,
                spacing: 14,
                itemBuilder: (context, index) {
                  final item = currentCat.items[index];
                  return _CollectionCard(
                    video: item,
                    focusNode: index == 0 ? _collectionsFocusNode : null,
                    onSelect: () {
                      if (widget.onSelectVideo != null) {
                        widget.onSelectVideo!(item);
                      } else {
                        widget.onClose();
                      }
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatQualityLabel(int qn) {
    switch (qn) {
      case 127:
        return '8K 超高清';
      case 120:
        return '4K 超清';
      case 116:
        return '1080P 60帧';
      case 80:
        return '1080P 高清';
      case 64:
        return '720P 高清';
      case 32:
        return '480P 清晰';
      default:
        return '$qn P';
    }
  }
}

class _CollectionCategory {
  final String label;
  final List<VideoItemModel> items;

  const _CollectionCategory({required this.label, required this.items});
}

/// 露头提示条：仅在底部露出一行，提示下方有合集与作品，按OK或向下展开
class _CollectionsPeekBar extends StatelessWidget {
  final List<_CollectionCategory> categories;
  final FocusNode focusNode;
  final VoidCallback onExpand;

  const _CollectionsPeekBar({
    required this.categories,
    required this.focusNode,
    required this.onExpand,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final hintText = categories.map((c) => c.label.split(' ')[0]).join(' · ');

    return TvButton(
      stableKey: 'recommend.collections.peek',
      focusNode: focusNode,
      variant: TvButtonVariant.text,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      onClick: onExpand,
      onDirection: (direction) {
        if (direction == TraversalDirection.down) {
          onExpand();
          return true;
        }
        return false;
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.keyboard_double_arrow_up_rounded,
            size: 16,
            color: tokens.accent,
          ),
          const SizedBox(width: 6),
          Text(
            '$hintText (按OK展开)',
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// 合集卡片组件
class _CollectionCard extends StatefulWidget {
  final VideoItemModel video;
  final FocusNode? focusNode;
  final VoidCallback onSelect;

  const _CollectionCard({
    required this.video,
    this.focusNode,
    required this.onSelect,
  });

  @override
  State<_CollectionCard> createState() => _CollectionCardState();
}

class _CollectionCardState extends State<_CollectionCard> {
  bool _isFocused = false;

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return TvCard(
      stableKey: 'recommend.collection.${widget.video.bvid}',
      focusNode: widget.focusNode,
      onFocusChange: (focused) => setState(() => _isFocused = focused),
      onClick: widget.onSelect,
      child: SizedBox(
        width: 210,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.vertical(
                top: tokens.cardRadius.topLeft,
              ),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    TvImage(imageUrl: widget.video.pic),
                    if (widget.video.duration > 0)
                      Positioned(
                        right: 6,
                        bottom: 6,
                        child: AnimatedContainer(
                          duration: resolveTvMotion(context, tokens.motionFast),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: tokens.canvas.withValues(alpha: 0.82),
                            borderRadius: tokens.cardRadius,
                          ),
                          child: Text(
                            Formatters.formatDuration(widget.video.duration),
                            style: TextStyle(
                              color: tokens.textPrimary,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Text(
                  widget.video.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _isFocused
                        ? tokens.textPrimary
                        : tokens.textSecondary,
                    fontSize: 12,
                    fontWeight: _isFocused ? FontWeight.bold : FontWeight.w500,
                    height: 1.25,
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

/// 点赞按钮 (支持遥控器 OK 键长按蓄力三连动画)
class _LikeActionItem extends StatelessWidget {
  final bool hasLike;
  final bool isLongPressing;
  final double progress;
  final VoidCallback onStartPress;
  final VoidCallback onFinishPress;

  const _LikeActionItem({
    required this.hasLike,
    required this.isLongPressing,
    required this.progress,
    required this.onStartPress,
    required this.onFinishPress,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return TvButton(
      stableKey: 'recommend.like',
      variant: TvButtonVariant.outlined,
      selected: hasLike,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      onClick: onFinishPress,
      onLongClick: onStartPress,
      child: AnimatedContainer(
        duration: resolveTvMotion(context, tokens.motionFast),
        curve: tokens.enterCurve,
        width: 130,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: hasLike ? tokens.accent.withValues(alpha: 0.20) : tokens.glass,
          borderRadius: tokens.cardRadius,
          border: Border.all(
            color: hasLike
                ? tokens.accent
                : (isLongPressing ? tokens.warning : tokens.hairline),
            width: 1.5,
          ),
        ),
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            if (isLongPressing)
              Positioned.fill(
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: progress,
                  child: AnimatedContainer(
                    duration: resolveTvMotion(context, tokens.motionFast),
                    decoration: BoxDecoration(
                      color: tokens.warning.withValues(alpha: 0.28),
                      borderRadius: tokens.cardRadius,
                    ),
                  ),
                ),
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  hasLike ? Icons.thumb_up_alt_rounded : Icons.thumb_up_rounded,
                  size: 16,
                  color: hasLike
                      ? tokens.accent
                      : (isLongPressing ? tokens.warning : tokens.textPrimary),
                ),
                const SizedBox(width: 6),
                Text(
                  isLongPressing ? '蓄力三连...' : (hasLike ? '已点赞' : '点赞'),
                  style: TextStyle(
                    color: hasLike
                        ? tokens.accent
                        : (isLongPressing
                              ? tokens.warning
                              : tokens.textPrimary),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 底部简单操作按钮 (点踩、投币、收藏)
class _SimpleActionItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isActive;
  final VoidCallback onSelect;

  const _SimpleActionItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isActive,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return TvButton(
      stableKey: 'recommend.action.$label',
      variant: TvButtonVariant.outlined,
      selected: isActive,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      onClick: onSelect,
      child: AnimatedContainer(
        duration: resolveTvMotion(context, tokens.motionFast),
        curve: tokens.enterCurve,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isActive
              ? tokens.accent.withValues(alpha: 0.18)
              : tokens.glass,
          borderRadius: tokens.cardRadius,
          border: Border.all(
            color: isActive ? tokens.accent : tokens.hairline,
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isActive ? activeIcon : icon,
              size: 16,
              color: isActive ? tokens.accent : tokens.textPrimary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isActive ? tokens.accent : tokens.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 播放进度条组件 (获得默认落焦点)
class _ProgressBarItem extends StatelessWidget {
  final FocusNode focusNode;
  final Duration position;
  final Duration duration;
  final bool isPlaying;
  final bool isBuffering;
  final VoidCallback onTogglePlay;
  final ValueChanged<int> onSeekRelative;

  const _ProgressBarItem({
    required this.focusNode,
    required this.position,
    required this.duration,
    required this.isPlaying,
    required this.isBuffering,
    required this.onTogglePlay,
    required this.onSeekRelative,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final double progress = duration.inMilliseconds > 0
        ? (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;

    return TvMaterialInteractiveSurface(
      stableKey: 'recommend.progress',
      focusNode: focusNode,
      autofocus: true,
      onClick: onTogglePlay,
      onDirection: (direction) {
        if (direction == TraversalDirection.left) {
          onSeekRelative(-10);
          return true;
        }
        if (direction == TraversalDirection.right) {
          onSeekRelative(10);
          return true;
        }
        return false;
      },
      style: TvSurfaceDefaults.colors(TvMaterialTheme.of(context)),
      child: AnimatedContainer(
        duration: resolveTvMotion(context, tokens.motionFast),
        curve: tokens.enterCurve,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: tokens.glass,
          borderRadius: tokens.cardRadius,
          border: Border.all(color: tokens.hairline, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isPlaying
                      ? Icons.pause_circle_rounded
                      : Icons.play_circle_rounded,
                  size: 20,
                  color: tokens.accent,
                ),
                const SizedBox(width: 8),
                Text(
                  Formatters.formatDuration(position.inSeconds),
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
                Text(
                  ' / ',
                  style: TextStyle(color: tokens.textMuted, fontSize: 13),
                ),
                Text(
                  Formatters.formatDuration(duration.inSeconds),
                  style: TextStyle(color: tokens.textSecondary, fontSize: 13),
                ),
                const Spacer(),
                Text(
                  '左右方向键快进快退 · OK键播放/暂停',
                  style: TextStyle(color: tokens.textMuted, fontSize: 11),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // 进度条槽
            LayoutBuilder(
              builder: (context, constraints) {
                return Stack(
                  children: [
                    AnimatedContainer(
                      duration: resolveTvMotion(context, tokens.motionFast),
                      height: 5,
                      width: constraints.maxWidth,
                      decoration: BoxDecoration(
                        color: tokens.glassStrong,
                        borderRadius: tokens.pillRadius,
                      ),
                    ),
                    AnimatedContainer(
                      duration: resolveTvMotion(context, tokens.motionFast),
                      height: 5,
                      width: constraints.maxWidth * progress,
                      decoration: BoxDecoration(
                        color: tokens.accent,
                        borderRadius: tokens.pillRadius,
                        boxShadow: [
                          BoxShadow(
                            color: tokens.accent.withValues(alpha: 0.48),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// 第三行快捷设置项 (弹幕、画质、倍速、设置)
class _QuickSettingItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onSelect;

  const _QuickSettingItem({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return TvButton(
      stableKey: 'recommend.quick.$label',
      variant: TvButtonVariant.outlined,
      selected: isActive,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      onClick: onSelect,
      child: AnimatedContainer(
        duration: resolveTvMotion(context, tokens.motionFast),
        curve: tokens.enterCurve,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isActive
              ? tokens.accent.withValues(alpha: 0.16)
              : tokens.glass,
          borderRadius: tokens.cardRadius,
          border: Border.all(
            color: isActive ? tokens.accent : tokens.hairline,
            width: 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: isActive ? tokens.accent : tokens.textPrimary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isActive ? tokens.accent : tokens.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 画质选择浮层对话框
class _QualityDialog extends StatelessWidget {
  final List<VideoQualityItem> qualities;
  final int currentQn;
  final ValueChanged<int> onSelect;
  final VoidCallback onClose;

  const _QualityDialog({
    required this.qualities,
    required this.currentQn,
    required this.onSelect,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final bool hasCurrent = qualities.any((q) => q.qn == currentQn);
    return TvFocusScope(
      stableKey: 'modal.recommend.quality',
      modal: true,
      capturesFocus: true,
      child: Center(
        child: TvFocusGroup(
          horizontalEdge: TvEdgeBehavior.stop,
          verticalEdge: TvEdgeBehavior.stop,
          child: AnimatedContainer(
            duration: resolveTvMotion(context, tokens.motionMedium),
            width: 320,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: tokens.surfaceRaised.withValues(alpha: 0.96),
              borderRadius: tokens.panelRadius,
              border: Border.all(color: tokens.hairline),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '画质选择',
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                ...qualities.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final q = entry.value;
                  final isCur = q.qn == currentQn;
                  return TvButton(
                    stableKey: 'recommend.quality.${q.qn}',
                    variant: TvButtonVariant.outlined,
                    selected: isCur,
                    autofocus: isCur || (!hasCurrent && idx == 0),
                    onClick: () => onSelect(q.qn),
                    child: Row(
                      children: [
                        Text(
                          q.desc,
                          style: TextStyle(
                            color: isCur ? tokens.accent : tokens.textPrimary,
                            fontSize: 14,
                            fontWeight: isCur
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                        const Spacer(),
                        if (isCur)
                          Icon(
                            Icons.check_rounded,
                            color: tokens.accent,
                            size: 16,
                          ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 设置弹层 (连播方式、弹幕参数调节)
class _SettingsDialog extends StatelessWidget {
  final TvPlayMode playMode;
  final double danmakuSize;
  final double danmakuSpeed;
  final double danmakuArea;
  final ValueChanged<TvPlayMode> onSelectPlayMode;
  final ValueChanged<double> onSelectDanmakuSize;
  final ValueChanged<double> onSelectDanmakuSpeed;
  final ValueChanged<double> onSelectDanmakuArea;
  final VoidCallback onClose;

  const _SettingsDialog({
    required this.playMode,
    required this.danmakuSize,
    required this.danmakuSpeed,
    required this.danmakuArea,
    required this.onSelectPlayMode,
    required this.onSelectDanmakuSize,
    required this.onSelectDanmakuSpeed,
    required this.onSelectDanmakuArea,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return TvFocusScope(
      stableKey: 'modal.recommend.settings',
      modal: true,
      capturesFocus: true,
      child: Center(
        child: TvFocusGroup(
          horizontalEdge: TvEdgeBehavior.stop,
          verticalEdge: TvEdgeBehavior.stop,
          child: AnimatedContainer(
            duration: resolveTvMotion(context, tokens.motionMedium),
            width: 380,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: tokens.surfaceRaised.withValues(alpha: 0.97),
              borderRadius: tokens.panelRadius,
              border: Border.all(color: tokens.hairline),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '播放器设置',
                      style: TextStyle(
                        color: tokens.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    TvIconButton(
                      stableKey: 'recommend.settings.close',
                      icon: const Icon(Icons.close_rounded, size: 20),
                      outlined: true,
                      onClick: onClose,
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // 播放模式
                Text(
                  '播放方式',
                  style: TextStyle(color: tokens.textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    TvButton(
                      stableKey: 'recommend.settings.playMode.sequence',
                      variant: TvButtonVariant.outlined,
                      selected: playMode == TvPlayMode.sequence,
                      autofocus: true,
                      onClick: () => onSelectPlayMode(TvPlayMode.sequence),
                      child: const Text('顺序连播'),
                    ),
                    const SizedBox(width: 12),
                    TvButton(
                      stableKey: 'recommend.settings.playMode.loopSingle',
                      variant: TvButtonVariant.outlined,
                      selected: playMode == TvPlayMode.loopSingle,
                      onClick: () => onSelectPlayMode(TvPlayMode.loopSingle),
                      child: const Text('单集循环'),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // 弹幕设置
                Text(
                  '弹幕字号',
                  style: TextStyle(color: tokens.textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _buildSizePill('小', 0.8, danmakuSize, onSelectDanmakuSize),
                    const SizedBox(width: 8),
                    _buildSizePill('标准', 1.0, danmakuSize, onSelectDanmakuSize),
                    const SizedBox(width: 8),
                    _buildSizePill('大', 1.3, danmakuSize, onSelectDanmakuSize),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSizePill(
    String label,
    double val,
    double cur,
    ValueChanged<double> onSelect,
  ) {
    final isCur = (cur - val).abs() < 0.05;
    return TvButton(
      stableKey: 'recommend.settings.size.$label',
      variant: TvButtonVariant.outlined,
      selected: isCur,
      onClick: () => onSelect(val),
      child: Text(label),
    );
  }
}
