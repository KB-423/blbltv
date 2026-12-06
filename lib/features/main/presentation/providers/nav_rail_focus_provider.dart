import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../router/route_paths.dart';

/// 顶部导航栏展示模式
enum TopBarDisplayMode {
  full, // 品牌、辅助操作与主分类完整显示
  compact, // 仅保留主分类、必要图标与时钟
  hidden, // 命令栏淡出隐藏（纯享播放模式）
}

/// 控制 TV 顶部导航栏展示模式的 Notifier
class TopBarDisplayModeNotifier extends Notifier<TopBarDisplayMode> {
  @override
  TopBarDisplayMode build() => TopBarDisplayMode.full;

  void showFull() => state = TopBarDisplayMode.full;
  void showCompact() => state = TopBarDisplayMode.compact;
  void hide() => state = TopBarDisplayMode.hidden;
  void setMode(TopBarDisplayMode mode) => state = mode;
}

final topBarDisplayModeProvider =
    NotifierProvider<TopBarDisplayModeNotifier, TopBarDisplayMode>(
      TopBarDisplayModeNotifier.new,
    );

/// TV 顶部导航栏全局焦点服务
/// 管理顶部分类栏与工具栏焦点，支持内容区通过向上键或返回键随时平滑切回
class NavRailFocusService {
  // 持久化分类栏 FocusNodes（全局单例生命周期，杜绝折叠重建时的空指针与走焦失败）
  final FocusNode searchFocusNode = FocusNode(debugLabel: 'TopSearchAction');
  final FocusNode historyFocusNode = FocusNode(debugLabel: 'TopHistoryAction');
  final FocusNode avatarFocusNode = FocusNode(debugLabel: 'TopAvatarAction');
  final FocusNode liveFocusNode = FocusNode(debugLabel: 'CategoryBarLiveTab');
  final FocusNode recommendFocusNode = FocusNode(
    debugLabel: 'CategoryBarRecommendTab',
  );
  final FocusNode popularFocusNode = FocusNode(
    debugLabel: 'CategoryBarPopularTab',
  );
  final FocusNode channelFocusNode = FocusNode(
    debugLabel: 'CategoryBarChannelTab',
  );
  final FocusNode dynamicsFocusNode = FocusNode(
    debugLabel: 'CategoryBarDynamicsTab',
  );
  final FocusNode bangumiFocusNode = FocusNode(
    debugLabel: 'CategoryBarBangumiTab',
  );
  final FocusNode cinemaFocusNode = FocusNode(
    debugLabel: 'CategoryBarCinemaTab',
  );

  FocusNode? _selectedCategoryNode;
  TvFocusRequester? _selectedRequester;
  bool isNavRailFocused = false;

  bool Function()? _onContentFocusRequested;
  Object? _contentFocusToken;

  /// 注册当前选中导航 Tab 的 FocusNode
  void registerSelectedNode(FocusNode? node) {
    _selectedCategoryNode = node;
  }

  void registerSelectedRequester(TvFocusRequester? requester) {
    _selectedRequester = requester;
  }

  /// 注册「推荐」Tab 专属 FocusNode（兼容旧代码）
  void registerRecommendNode(FocusNode? node) {
    // 默认已由 recommendFocusNode 持久托管
  }

  /// 注册内容区域向下交接焦点回调 (从分类栏按向下键时精准恢复原卡片)
  Object registerContentFocusCallback(bool Function()? callback) {
    final token = Object();
    _contentFocusToken = token;
    _onContentFocusRequested = callback;
    return token;
  }

  /// 仅当前页面仍拥有内容交接回调时注销，避免旧页面销毁覆盖新页面回调。
  void unregisterContentFocusCallback(Object token) {
    if (!identical(_contentFocusToken, token)) return;
    _contentFocusToken = null;
    _onContentFocusRequested = null;
  }

  /// 向下键触发内容区焦点恢复
  bool focusContent() {
    return _onContentFocusRequested?.call() ?? false;
  }

  /// 侧边栏/顶栏任意项焦点变更通知
  void notifyFocusChange(bool focused) {
    isNavRailFocused = focused;
  }

  /// 根据路由路径获取对应的分类 Tab FocusNode
  FocusNode getFocusNodeForPath(String path) {
    if (path == RoutePaths.search) return searchFocusNode;
    if (path == RoutePaths.user) return historyFocusNode;
    if (path == RoutePaths.settings) return avatarFocusNode;
    if (path == RoutePaths.live) return liveFocusNode;
    if (path == RoutePaths.popular) return popularFocusNode;
    if (path == RoutePaths.channel || path == RoutePaths.partition) {
      return channelFocusNode;
    }
    if (path == RoutePaths.dynamics) return dynamicsFocusNode;
    if (path == RoutePaths.bangumi) return bangumiFocusNode;
    if (path == RoutePaths.cinema) return cinemaFocusNode;
    return recommendFocusNode;
  }

  /// 将遥控器焦点平滑切换回顶部导轨当前选中的项（优先指定路径/当前选中，否则落焦推荐）
  bool focusSelected([String? currentPath]) {
    if (currentPath != null) {
      final pathNode = getFocusNodeForPath(currentPath);
      if (pathNode.canRequestFocus) {
        pathNode.requestFocus();
        isNavRailFocused = true;
        return true;
      }
    }
    final requester = _selectedRequester;
    if (requester != null &&
        requester.requestFocusNow(reason: TvFocusReason.routeReturn)) {
      isNavRailFocused = true;
      return true;
    }
    final target =
        (currentPath != null ? getFocusNodeForPath(currentPath) : null) ??
        _selectedCategoryNode ??
        recommendFocusNode;
    if (target.canRequestFocus) {
      target.requestFocus();
      isNavRailFocused = true;
      return true;
    }
    return false;
  }

  /// 强制落焦「推荐」Tab
  bool focusRecommend() {
    if (recommendFocusNode.canRequestFocus) {
      recommendFocusNode.requestFocus();
      isNavRailFocused = true;
      return true;
    }
    return focusSelected();
  }

  void dispose() {
    searchFocusNode.dispose();
    historyFocusNode.dispose();
    avatarFocusNode.dispose();
    liveFocusNode.dispose();
    recommendFocusNode.dispose();
    popularFocusNode.dispose();
    channelFocusNode.dispose();
    dynamicsFocusNode.dispose();
    bangumiFocusNode.dispose();
  }
}

/// Riverpod Provider
final navRailFocusServiceProvider = Provider<NavRailFocusService>((ref) {
  return NavRailFocusService();
});

/// 兼容老代码的导轨显隐 Provider (映射至 topBarDisplayModeProvider)
class NavRailVisibilityNotifier extends Notifier<bool> {
  @override
  bool build() {
    final mode = ref.watch(topBarDisplayModeProvider);
    return mode != TopBarDisplayMode.hidden;
  }

  void show() => ref.read(topBarDisplayModeProvider.notifier).showFull();
  void hide() => ref.read(topBarDisplayModeProvider.notifier).hide();
  void setVisible(bool visible) {
    if (visible) {
      show();
    } else {
      hide();
    }
  }
}

final navRailVisibilityProvider =
    NotifierProvider<NavRailVisibilityNotifier, bool>(
      NavRailVisibilityNotifier.new,
    );
