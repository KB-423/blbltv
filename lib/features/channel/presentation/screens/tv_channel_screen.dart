import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../core/utils/tv_center_locked_scroll.dart';
import '../../../../router/route_paths.dart';
import '../../../../widgets/tv_status_view.dart';
import '../../../../widgets/tv_page_header.dart';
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
  final Map<int, FocusNode> _gridFocusNodes = {};

  final ScrollController _mainScrollController = ScrollController();
  final ScrollController _subScrollController = ScrollController();
  final ScrollController _gridScrollController = ScrollController();
  late final TvLazyListState _mainListState = TvLazyListState(
    controller: _mainScrollController,
    ownsController: false,
  );
  late final TvLazyListState _subListState = TvLazyListState(
    controller: _subScrollController,
    ownsController: false,
  );
  late final TvLazyListState _gridListState = TvLazyListState(
    controller: _gridScrollController,
    ownsController: false,
  );

  bool _isGridFocused = false;
  bool _isSubFocused = false;
  bool _isMainFocused = false;
  int _lastGridIndex = 0;
  Object? _contentFocusRegistration;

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

  FocusNode _getGridFocusNode(int index) {
    return _gridFocusNodes.putIfAbsent(
      index,
      () => FocusNode(debugLabel: 'ChannelVideoCard_$index'),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _contentFocusRegistration = ref
            .read(navRailFocusServiceProvider)
            .registerContentFocusCallback(_restoreRememberedContentFocus);
      }
    });
  }

  bool _restoreRememberedContentFocus() {
    if (!mounted) return false;
    final state = ref.read(channelProvider);
    if (_isGridFocused) {
      final node = _getGridFocusNode(_lastGridIndex);
      if (node.context?.mounted == true && node.canRequestFocus) {
        node.requestFocus();
        TvCenterLockedScrollHelper.scrollToFocusedItem(
          controller: _gridScrollController,
          index: _lastGridIndex ~/ 4,
          itemExtent: 220.0,
        );
        return true;
      }
    }
    if (_isSubFocused) {
      final node = _getSubFocusNode(state.selectedSubIndex);
      if (node.context?.mounted == true && node.canRequestFocus) {
        node.requestFocus();
        return true;
      }
    }
    if (_isMainFocused) {
      final node = _getMainFocusNode(state.selectedMainIndex);
      if (node.context?.mounted == true && node.canRequestFocus) {
        node.requestFocus();
        return true;
      }
    }
    final fallback = _getSubFocusNode(state.selectedSubIndex);
    if (fallback.context?.mounted == true && fallback.canRequestFocus) {
      fallback.requestFocus();
      return true;
    }
    return false;
  }

  @override
  void dispose() {
    for (final node in _mainFocusNodes.values) {
      node.dispose();
    }
    for (final node in _subFocusNodes.values) {
      node.dispose();
    }
    for (final node in _gridFocusNodes.values) {
      node.dispose();
    }
    _mainScrollController.dispose();
    _subScrollController.dispose();
    _gridScrollController.dispose();

    // 离开页面时恢复顶栏全显
    try {
      final registration = _contentFocusRegistration;
      if (registration != null) {
        ref
            .read(navRailFocusServiceProvider)
            .unregisterContentFocusCallback(registration);
      }
      ref.read(topBarDisplayModeProvider.notifier).showFull();
    } catch (_) {}

    super.dispose();
  }

  void _handleBack() {
    // 返回键直接回到顶栏；主频道、细分频道和视频网格是平级内容区域，
    // 区域间切换只使用左右方向键，不再通过返回键逐级回退。
    ref.read(topBarDisplayModeProvider.notifier).showFull();
    TvFocusCoordinator.instance.focusTo(TvFocusId.navChannel);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final channelState = ref.watch(channelProvider);
    final notifier = ref.read(channelProvider.notifier);

    return TvBackHandler(
      enabled: _isGridFocused || _isSubFocused || _isMainFocused,
      onBack: _handleBack,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            tokens.pageInset - 8,
            8,
            tokens.pageInset - 8,
            24,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ================= 左侧：细分频道导轨面板 =================
              _buildLeftChannelsPanel(channelState, notifier),

              const SizedBox(width: 24),

              // ================= 右侧：细分频道视频选择卡片网格 =================
              Expanded(child: _buildRightVideoGrid(channelState, notifier)),
            ],
          ),
        ),
      ),
    );
  }

  /// 构建左侧细分频道面板 (包含一级分类 + 二级细分频道)
  Widget _buildLeftChannelsPanel(ChannelState state, ChannelNotifier notifier) {
    final tokens = TvDesignSystem.of(context);
    final mainChannels = MainChannel.defaultChannels;
    final activeMain = state.currentMainChannel;
    final subChannels = activeMain.subChannels;

    return Container(
      width: 254,
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          tokens.glass,
          tokens.canvas.withValues(alpha: 0.28),
        ),
        borderRadius: tokens.panelRadius,
        border: Border.all(color: tokens.hairline),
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
              child: TvLazyColumn(
                state: _mainListState,
                focusGroupKey: 'channel.main.list',
                memoryKey: 'channel.main.list',
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 8,
                ),
                spacing: 6,
                itemCount: mainChannels.length,
                itemBuilder: (context, index) {
                  final ch = mainChannels[index];
                  final isSelected = index == state.selectedMainIndex;
                  final node = _getMainFocusNode(index);
                  final theme = TvMaterialTheme.of(context);

                  return TvMaterialInteractiveSurface(
                    stableKey: 'channel.main.${ch.name}',
                    focusNode: node,
                    selected: isSelected,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 8,
                    ),
                    style: TvSurfaceDefaults.colors(theme),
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
                    onClick: () {
                      notifier.selectMainChannel(index);
                      // 按确定键直接聚焦至对应细分频道
                      final subNode = _getSubFocusNode(state.selectedSubIndex);
                      if (subNode.canRequestFocus) {
                        subNode.requestFocus();
                      }
                    },
                    onDirection: (direction) {
                      if (direction == TraversalDirection.up && index == 0) {
                        ref.read(topBarDisplayModeProvider.notifier).showFull();
                        return TvFocusCoordinator.instance.focusTo(
                          TvFocusId.navChannel,
                        );
                      }
                      // 向左：平滑交接回顶部分类栏
                      if (direction == TraversalDirection.left) {
                        ref.read(topBarDisplayModeProvider.notifier).showFull();
                        return TvFocusCoordinator.instance.focusTo(
                          TvFocusId.navChannel,
                        );
                      }
                      // 向右：进入细分频道列表
                      if (direction == TraversalDirection.right) {
                        final subNode = _getSubFocusNode(
                          state.selectedSubIndex,
                        );
                        if (subNode.canRequestFocus) {
                          subNode.requestFocus();
                          return true;
                        }
                      }
                      return false;
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(ch.icon, size: 20),
                        const SizedBox(height: 3),
                        Text(
                          ch.name,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),

          // 分割线
          Container(width: 1, color: tokens.hairline),

          // 2. 二级细分频道列表 (拉取出来的细分频道，如单机游戏、电竞、手游...)
          Expanded(
            child: TvFocusGroup(
              id: TvFocusId.regionChannelSub,
              enter: TvEnterBehavior.restore,
              horizontalEdge: TvEdgeBehavior.stop,
              verticalEdge: TvEdgeBehavior.leave,
              child: TvLazyColumn(
                state: _subListState,
                focusGroupKey: 'channel.sub.list',
                memoryKey: 'channel.sub.list',
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 8,
                ),
                spacing: 6,
                itemCount: subChannels.length,
                itemBuilder: (context, index) {
                  final sub = subChannels[index];
                  final isSelected = index == state.selectedSubIndex;
                  final node = _getSubFocusNode(index);
                  final theme = TvMaterialTheme.of(context);

                  return TvMaterialInteractiveSurface(
                    stableKey: 'channel.sub.${sub.name}',
                    autofocus: index == 0 && state.selectedMainIndex == 0,
                    isEntry: index == 0,
                    focusNode: node,
                    selected: isSelected,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    style: TvSurfaceDefaults.colors(theme),
                    onFocusChange: (focused) {
                      if (focused) {
                        setState(() {
                          _isSubFocused = true;
                          _isMainFocused = false;
                          _isGridFocused = false;
                          _lastGridIndex = 0;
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
                    onClick: () {
                      notifier.selectSubChannel(index);
                      // 按确定键直接进入右侧卡片网格
                      final gridNode = _getGridFocusNode(0);
                      if (gridNode.canRequestFocus) {
                        gridNode.requestFocus();
                      }
                    },
                    onDirection: (direction) {
                      if (direction == TraversalDirection.up && index == 0) {
                        ref.read(topBarDisplayModeProvider.notifier).showFull();
                        return TvFocusCoordinator.instance.focusTo(
                          TvFocusId.navChannel,
                        );
                      }
                      // 向左：关键修复！顺利进入左侧一级主频道选择
                      if (direction == TraversalDirection.left) {
                        final mainNode = _getMainFocusNode(
                          state.selectedMainIndex,
                        );
                        if (mainNode.canRequestFocus) {
                          mainNode.requestFocus();
                          return true;
                        }
                      }
                      // 向右：顺利进入右侧视频卡片网格
                      if (direction == TraversalDirection.right) {
                        final gridNode = _getGridFocusNode(0);
                        if (gridNode.canRequestFocus) {
                          gridNode.requestFocus();
                          return true;
                        }
                      }
                      return false;
                    },
                    child: Text(
                      sub.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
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
  Widget _buildRightVideoGrid(ChannelState state, ChannelNotifier notifier) {
    return state.videos.when(
      loading: () =>
          const Center(child: TvLoadingView(message: '正在拉取细分频道视频...')),
      error: (error, stack) => Center(
        child: TvErrorView(error: error.toString(), onRetry: notifier.refresh),
      ),
      data: (videos) {
        final tokens = TvDesignSystem.of(context);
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
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: 16),
              child: TvPageHeader(
                eyebrow: '探索',
                title:
                    '${state.currentMainChannel.name} · ${state.currentSubChannel.name}',
                description: '浏览当前分区的最新视频',
                trailing: DecoratedBox(
                  decoration: BoxDecoration(
                    color: tokens.glass,
                    borderRadius: tokens.pillRadius,
                    border: Border.all(color: tokens.hairline),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    child: Text(
                      '${videos.length} 个视频',
                      style: TextStyle(
                        color: tokens.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // 视频卡片网格 (4列)
            Expanded(
              child: TvFocusGroup(
                id: TvFocusId.regionChannelGrid,
                enter: TvEnterBehavior.restore,
                horizontalEdge: TvEdgeBehavior.stop,
                verticalEdge: TvEdgeBehavior.leave,
                child: TvLazyVerticalGrid(
                  state: _gridListState,
                  focusGroupKey: 'channel.video.grid',
                  memoryKey: 'channel.video.grid',
                  crossAxisCount: 4,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  childAspectRatio: 16 / 15.0,
                  contentPadding: const EdgeInsets.fromLTRB(6, 6, 6, 24),
                  itemCount: videos.length + (state.isLoadingMore ? 4 : 0),
                  itemBuilder: (context, index) {
                    if (index >= videos.length) {
                      final loadingTokens = TvDesignSystem.of(context);
                      return Container(
                        decoration: BoxDecoration(
                          color: loadingTokens.glass,
                          borderRadius: loadingTokens.cardRadius,
                        ),
                        child: Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                loadingTokens.textMuted,
                              ),
                            ),
                          ),
                        ),
                      );
                    }

                    final video = videos[index];
                    final isCol0 = (index % 4) == 0;

                    return TvVideoCard(
                      video: video,
                      ensureVisibleOnFocus: false,
                      focusNode: _getGridFocusNode(index),
                      onFocusChange: (focused) {
                        if (focused) {
                          setState(() {
                            _isGridFocused = true;
                            _isSubFocused = false;
                            _isMainFocused = false;
                            _lastGridIndex = index;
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
                        if (direction == TraversalDirection.up && index < 4) {
                          ref
                              .read(topBarDisplayModeProvider.notifier)
                              .showFull();
                          return TvFocusCoordinator.instance.focusTo(
                            TvFocusId.navChannel,
                          );
                        }
                        // 在第 0 列按向左方向键时，关键修复！平滑交接回左侧细分频道列表当前项
                        if (direction == TraversalDirection.left && isCol0) {
                          final subNode = _getSubFocusNode(
                            state.selectedSubIndex,
                          );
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
