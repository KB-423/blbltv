import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/utils/tv_center_locked_scroll.dart';
import '../../../../router/route_paths.dart';
import '../../../../widgets/tv_status_view.dart';
import '../../../home/presentation/widgets/tv_video_card.dart';
import '../../../main/presentation/providers/nav_rail_focus_provider.dart';
import '../../data/models/channel_item_model.dart';
import '../providers/channel_provider.dart';

/// TV 频道与细分专区卡片屏幕 (全量真实官方接口，零Mock)
/// 架构设计与寻焦流转：
/// 1. 左侧一级主频道列 (列1) <==> 二级细分频道列 (列2) <==> 右侧卡片网格 (列3)
/// 2. 向左/向右双向丝滑流转：从网格向左回退到细分频道，从细分频道向左进入一级主频道选择
/// 3. 顶栏联动：进入网格第二行 (index >= 4) 时通知顶栏进入精简收起模式，回首行或左侧面板时恢复展开
class TvChannelScreen extends ConsumerStatefulWidget {
  const TvChannelScreen({super.key});

  @override
  ConsumerState<TvChannelScreen> createState() => _TvChannelScreenState();
}

class _TvChannelScreenState extends ConsumerState<TvChannelScreen> {
  final Map<int, FocusNode> _mainFocusNodes = {};
  final Map<int, FocusNode> _subFocusNodes = {};
  final FocusNode _firstCardFocusNode =
      FocusNode(debugLabel: 'ChannelFirstVideoCard');

  final ScrollController _mainScrollController = ScrollController();
  final ScrollController _subScrollController = ScrollController();
  final ScrollController _gridScrollController = ScrollController();

  bool _isGridFocused = false;
  bool _isSubFocused = false;
  bool _isMainFocused = false;

  FocusNode _getMainFocusNode(int index) {
    return _mainFocusNodes.putIfAbsent(
      index,
      () => FocusNode(debugLabel: 'ChannelMainCategory_$index'),
    );
  }

  FocusNode _getSubFocusNode(int index) {
    return _subFocusNodes.putIfAbsent(
      index,
      () => FocusNode(debugLabel: 'ChannelSubCategory_$index'),
    );
  }

  @override
  void dispose() {
    for (final node in _mainFocusNodes.values) {
      node.dispose();
    }
    for (final node in _subFocusNodes.values) {
      node.dispose();
    }
    _firstCardFocusNode.dispose();
    _mainScrollController.dispose();
    _subScrollController.dispose();
    _gridScrollController.dispose();

    // 离开页面时恢复顶栏全显
    try {
      ref.read(topBarDisplayModeProvider.notifier).showFull();
    } catch (_) {}

    super.dispose();
  }

  void _handleBack() {
    final state = ref.read(channelProvider);

    // 1. 若当前在右侧视频卡片网格，返回键回到左侧细分频道列表
    if (_isGridFocused) {
      final subNode = _getSubFocusNode(state.selectedSubIndex);
      if (subNode.canRequestFocus) {
        subNode.requestFocus();
      }
      ref.read(topBarDisplayModeProvider.notifier).showFull();
      return;
    }

    // 2. 若当前在细分频道列表，返回键回到一级主频道列表
    if (_isSubFocused) {
      final mainNode = _getMainFocusNode(state.selectedMainIndex);
      if (mainNode.canRequestFocus) {
        mainNode.requestFocus();
      }
      ref.read(topBarDisplayModeProvider.notifier).showFull();
      return;
    }

    // 3. 若当前在主频道列表，返回键交接回顶部分类栏「频道」Tab
    ref.read(topBarDisplayModeProvider.notifier).showFull();
    TvFocusCoordinator.instance.focusTo(
      TvFocusId.navChannel,
      waitNextFrame: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final channelState = ref.watch(channelProvider);
    final notifier = ref.read(channelProvider.notifier);

    return TvBackHandler(
      enabled: _isGridFocused || _isSubFocused || _isMainFocused,
      onBack: _handleBack,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Padding(
          padding: const EdgeInsets.fromLTRB(48, 8, 48, 24),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ================= 左侧：细分频道导轨面板 =================
              _buildLeftChannelsPanel(channelState, notifier),

              const SizedBox(width: 24),

              // ================= 右侧：细分频道视频选择卡片网格 =================
              Expanded(
                child: _buildRightVideoGrid(channelState, notifier),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 构建左侧细分频道面板 (包含一级分类 + 二级细分频道)
  Widget _buildLeftChannelsPanel(
    ChannelState state,
    ChannelNotifier notifier,
  ) {
    final mainChannels = MainChannel.defaultChannels;
    final activeMain = state.currentMainChannel;
    final subChannels = activeMain.subChannels;

    return Container(
      width: 268,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.10),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. 一级主频道紧凑图标列表 (动画、游戏、科技、影视等)
          TvFocusGroup(
            id: TvFocusId.regionChannelMain,
            enter: TvEnterBehavior.restore,
            horizontalEdge: TvEdgeBehavior.stop,
            verticalEdge: TvEdgeBehavior.leave,
            child: SizedBox(
              width: 104,
              child: ListView.builder(
                controller: _mainScrollController,
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                itemCount: mainChannels.length,
                itemBuilder: (context, index) {
                  final ch = mainChannels[index];
                  final isSelected = index == state.selectedMainIndex;
                  final node = _getMainFocusNode(index);

                  return TvFocusable(
                    focusNode: node,
                    enableEffects: false,
                    onFocusChange: (focused) {
                      if (focused) {
                        setState(() {
                          _isMainFocused = true;
                          _isSubFocused = false;
                          _isGridFocused = false;
                        });
                        ref.read(topBarDisplayModeProvider.notifier).showFull();
                        TvCenterLockedScrollHelper.scrollToFocusedItem(
                          controller: _mainScrollController,
                          index: index,
                          itemExtent: 52.0,
                        );
                        notifier.selectMainChannel(index);
                      }
                    },
                    onSelect: () {
                      notifier.selectMainChannel(index);
                      // 按确定键直接聚焦至对应细分频道
                      final subNode = _getSubFocusNode(state.selectedSubIndex);
                      if (subNode.canRequestFocus) {
                        subNode.requestFocus();
                      }
                    },
                    onDirection: (direction) {
                      // 向左：平滑交接回顶部分类栏
                      if (direction == TraversalDirection.left) {
                        ref.read(topBarDisplayModeProvider.notifier).showFull();
                        return TvFocusCoordinator.instance
                            .focusTo(TvFocusId.navChannel);
                      }
                      // 向右：进入细分频道列表
                      if (direction == TraversalDirection.right) {
                        final subNode = _getSubFocusNode(state.selectedSubIndex);
                        if (subNode.canRequestFocus) {
                          subNode.requestFocus();
                          return true;
                        }
                      }
                      return false;
                    },
                    child: const SizedBox.shrink(),
                    builder: (context, isFocused, child) {
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 8),
                        decoration: BoxDecoration(
                          color: isFocused
                              ? Colors.white.withValues(alpha: 0.22)
                              : (isSelected
                                  ? Colors.white.withValues(alpha: 0.12)
                                  : Colors.transparent),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isFocused
                                ? Colors.white
                                : (isSelected
                                    ? Colors.white38
                                    : Colors.transparent),
                            width: isFocused ? 1.5 : 0.8,
                          ),
                          boxShadow: isFocused
                              ? [
                                  BoxShadow(
                                    color: Colors.white.withValues(alpha: 0.25),
                                    blurRadius: 10,
                                  ),
                                ]
                              : null,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              ch.icon,
                              size: 20,
                              color: isFocused
                                  ? Colors.white
                                  : (isSelected
                                      ? const Color(0xFFFF6699)
                                      : Colors.white60),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              ch.name,
                              style: TextStyle(
                                color: isFocused || isSelected
                                    ? Colors.white
                                    : Colors.white54,
                                fontSize: 12,
                                fontWeight: isSelected || isFocused
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),

          // 分割线
          Container(
            width: 1,
            color: Colors.white.withValues(alpha: 0.08),
          ),

          // 2. 二级细分频道列表 (拉取出来的细分频道，如单机游戏、电竞、手游...)
          Expanded(
            child: TvFocusGroup(
              id: TvFocusId.regionChannelSub,
              enter: TvEnterBehavior.restore,
              horizontalEdge: TvEdgeBehavior.stop,
              verticalEdge: TvEdgeBehavior.leave,
              child: ListView.builder(
                controller: _subScrollController,
                padding:
                    const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                itemCount: subChannels.length,
                itemBuilder: (context, index) {
                  final sub = subChannels[index];
                  final isSelected = index == state.selectedSubIndex;
                  final node = _getSubFocusNode(index);

                  return TvFocusable(
                    autofocus: index == 0 && state.selectedMainIndex == 0,
                    isEntry: index == 0,
                    enableEffects: false,
                    focusNode: node,
                    onFocusChange: (focused) {
                      if (focused) {
                        setState(() {
                          _isSubFocused = true;
                          _isMainFocused = false;
                          _isGridFocused = false;
                        });
                        ref.read(topBarDisplayModeProvider.notifier).showFull();
                        TvCenterLockedScrollHelper.scrollToFocusedItem(
                          controller: _subScrollController,
                          index: index,
                          itemExtent: 44.0,
                        );
                        notifier.selectSubChannel(index);
                      }
                    },
                    onSelect: () {
                      notifier.selectSubChannel(index);
                      // 按确定键直接进入右侧卡片网格
                      if (_firstCardFocusNode.canRequestFocus) {
                        _firstCardFocusNode.requestFocus();
                      }
                    },
                    onDirection: (direction) {
                      // 向左：关键修复！顺利进入左侧一级主频道选择
                      if (direction == TraversalDirection.left) {
                        final mainNode = _getMainFocusNode(state.selectedMainIndex);
                        if (mainNode.canRequestFocus) {
                          mainNode.requestFocus();
                          return true;
                        }
                      }
                      // 向右：顺利进入右侧视频卡片网格
                      if (direction == TraversalDirection.right) {
                        if (_firstCardFocusNode.canRequestFocus) {
                          _firstCardFocusNode.requestFocus();
                          return true;
                        }
                      }
                      return false;
                    },
                    child: const SizedBox.shrink(),
                    builder: (context, isFocused, child) {
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: isFocused
                              ? Colors.white
                              : (isSelected
                                  ? const Color(0xFFFF6699).withValues(alpha: 0.22)
                                  : Colors.white.withValues(alpha: 0.04)),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isFocused
                                ? Colors.white
                                : (isSelected
                                    ? const Color(0xFFFF6699)
                                    : Colors.transparent),
                            width: isFocused ? 1.5 : 0.8,
                          ),
                          boxShadow: isFocused
                              ? [
                                  BoxShadow(
                                    color: Colors.white.withValues(alpha: 0.35),
                                    blurRadius: 12,
                                  ),
                                ]
                              : null,
                        ),
                        child: Text(
                          sub.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isFocused
                                ? Colors.black
                                : (isSelected
                                    ? const Color(0xFFFF85AD)
                                    : Colors.white70),
                            fontSize: 12.5,
                            fontWeight: isFocused || isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      );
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

  /// 构建右侧对应细分频道的视频选择卡片网格
  Widget _buildRightVideoGrid(
    ChannelState state,
    ChannelNotifier notifier,
  ) {
    return state.videos.when(
      loading: () => const Center(
        child: TvLoadingView(message: '正在拉取细分频道视频...'),
      ),
      error: (error, stack) => Center(
        child: TvErrorView(
          error: error.toString(),
          onRetry: notifier.refresh,
        ),
      ),
      data: (videos) {
        if (videos.isEmpty) {
          return Center(
            child: TvEmptyView(
              message: '该细分频道暂无视频',
              onRefresh: notifier.refresh,
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 细分频道标题与数量指示
            Padding(
              padding: const EdgeInsets.only(bottom: 12, left: 4),
              child: Row(
                children: [
                  Text(
                    '${state.currentMainChannel.name} · ${state.currentSubChannel.name}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${videos.length} 个视频',
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 视频卡片网格 (4列)
            Expanded(
              child: TvFocusGroup(
                id: TvFocusId.regionChannelGrid,
                enter: TvEnterBehavior.restore,
                horizontalEdge: TvEdgeBehavior.stop,
                verticalEdge: TvEdgeBehavior.leave,
                child: GridView.builder(
                  controller: _gridScrollController,
                  padding: const EdgeInsets.only(bottom: 24),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    crossAxisSpacing: 18,
                    mainAxisSpacing: 18,
                    childAspectRatio: 16 / 15.0,
                  ),
                  itemCount:
                      videos.length + (state.isLoadingMore ? 4 : 0),
                  itemBuilder: (context, index) {
                    if (index >= videos.length) {
                      return Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(Colors.white38),
                            ),
                          ),
                        ),
                      );
                    }

                    final video = videos[index];
                    final isCol0 = (index % 4) == 0;

                    return TvVideoCard(
                      video: video,
                      focusNode: index == 0 ? _firstCardFocusNode : null,
                      onFocusChange: (focused) {
                        if (focused) {
                          setState(() {
                            _isGridFocused = true;
                            _isSubFocused = false;
                            _isMainFocused = false;
                          });

                          // 居中锁定滚动
                          TvCenterLockedScrollHelper.scrollToFocusedItem(
                            controller: _gridScrollController,
                            index: index ~/ 4,
                            itemExtent: 220.0,
                          );

                          // 到底触发加载更多 (真分页)
                          if (index >= videos.length - 8) {
                            notifier.loadMore();
                          }

                          // 当焦点在第 2 行及以后 (index >= 4) 时，顶栏收起为精简模式；在第 1 行时恢复全显
                          if (index >= 4) {
                            ref
                                .read(topBarDisplayModeProvider.notifier)
                                .showCompact();
                          } else {
                            ref
                                .read(topBarDisplayModeProvider.notifier)
                                .showFull();
                          }
                        }
                      },
                      onDirection: (direction) {
                        // 在第 0 列按向左方向键时，关键修复！平滑交接回左侧细分频道列表当前项
                        if (direction == TraversalDirection.left && isCol0) {
                          final subNode = _getSubFocusNode(state.selectedSubIndex);
                          if (subNode.canRequestFocus) {
                            subNode.requestFocus();
                            return true;
                          }
                        }
                        return false;
                      },
                      onPlay: () {
                        // 进入全屏播放器
                        context.push(RoutePaths.playerWithBvid(video.bvid));
                      },
                    );
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
