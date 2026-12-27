import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/player/global_player_manager.dart';
import '../../../../core/player/player_overlay_state.dart';
import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../router/route_paths.dart';
import '../../../../widgets/tv_ambient_background.dart';
import '../../../../widgets/tv_image.dart';
import '../../../home/presentation/providers/recommend_player_provider.dart';
import '../../../popular/presentation/providers/popular_player_provider.dart';
import '../providers/nav_rail_focus_provider.dart';
import '../providers/shell_background_provider.dart';
import '../widgets/global_tv_video_surface.dart';
import '../widgets/tv_top_bar.dart';

/// TV 主框架 Shell，纯净分层架构：
/// 1. Stack 底层：全局播放器视窗 / Tab 指定底图 / 环境渐变画布。
/// 2. Stack 上层：单一命令栏 + 页面内容。
/// 3. compact 只收缩命令栏内部留白，hidden 才卸载命令栏。
class TvMainShell extends ConsumerStatefulWidget {
  final Widget child;
  final GoRouterState state;

  const TvMainShell({super.key, required this.child, required this.state});

  @override
  ConsumerState<TvMainShell> createState() => _TvMainShellState();
}

class _TvMainShellState extends ConsumerState<TvMainShell> {
  bool _isReadyToExit = false;
  Timer? _exitResetTimer;

  @override
  void dispose() {
    _exitResetTimer?.cancel();
    super.dispose();
  }

  TvFocusId _navIdForPath(String path) {
    if (path == RoutePaths.search) return TvFocusId.topSearch;
    if (path == RoutePaths.user) return TvFocusId.topHistory;
    if (path == RoutePaths.settings) return TvFocusId.topAvatar;
    if (path == RoutePaths.live) return TvFocusId.navLive;
    if (path == RoutePaths.popular) return TvFocusId.navPopular;
    if (path == RoutePaths.channel || path == RoutePaths.partition) {
      return TvFocusId.navChannel;
    }
    if (path == RoutePaths.dynamics) return TvFocusId.navDynamics;
    if (path == RoutePaths.bangumi) return TvFocusId.navBangumi;
    if (path == RoutePaths.cinema) return TvFocusId.navCinema;
    return TvFocusId.navRecommend;
  }

  bool _handleShellUnhandledBack() {
    final displayMode = ref.read(topBarDisplayModeProvider);
    final currentPath = widget.state.matchedLocation;
    final isHome =
        currentPath == RoutePaths.home || currentPath == RoutePaths.initial;
    final isPopular = currentPath == RoutePaths.popular;

    // 0. 纵深防御：若首页/热门仍处于纯享播放态，优先退出纯享恢复左侧视频栏，
    //    防止因状态不同步把焦点交给处于 Offstage 的顶栏而吞掉返回键。
    if (isHome && ref.read(recommendPlayerProvider).isPurePlayback) {
      ref.read(recommendPlayerProvider.notifier).exitPurePlayback();
      return true;
    }
    if (isPopular && ref.read(popularPlayerProvider).isPurePlayback) {
      ref.read(popularPlayerProvider.notifier).exitPurePlayback();
      return true;
    }

    // 1. 若顶栏当前处于隐藏或精简模式，恢复全显并交接焦点回对应分类 Tab
    if (displayMode != TopBarDisplayMode.full) {
      TvFocusCoordinator.instance.focusTo(
        _navIdForPath(currentPath),
        waitNextFrame: true,
        beforeFocus: () => ref.read(topBarDisplayModeProvider.notifier).showFull(),
      );
      return true;
    }

    // 2. 实时判定焦点：若不在顶栏，平滑交接回顶部分类栏
    if (!TvFocusCoordinator.instance.isTopNavFocused) {
      TvFocusCoordinator.instance.focusTo(_navIdForPath(currentPath));
      return true;
    }

    // 3. 若已在顶栏但非推荐首页，返回推荐首页
    if (currentPath != RoutePaths.home && currentPath != RoutePaths.initial) {
      context.go(RoutePaths.home);
      TvFocusCoordinator.instance.focusTo(TvFocusId.navRecommend, waitNextFrame: true);
      return true;
    }

    // 4. 已在推荐页顶栏：若处于退出窗口内，先硬停播并释放全局播放器再退出应用
    if (_isReadyToExit) {
      _exitResetTimer?.cancel();
      ref.read(globalPlayerManagerProvider.notifier).stopAndDisposeForExit().whenComplete(() {
        SystemNavigator.pop();
      });
      return true;
    }

    // 首次按返回提示并开启 2 秒退出窗口
    _exitResetTimer?.cancel();
    setState(() => _isReadyToExit = true);
    if (mounted) {
      ScaffoldMessenger.of(context).removeCurrentSnackBar();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('再按一次返回键退出'), duration: Duration(seconds: 2)));
    }
    _exitResetTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() => _isReadyToExit = false);
      }
    });
    return true;
  }

  Widget _buildBackground(ShellBackgroundState bgState, String currentPath) {
    final tokens = TvDesignSystem.of(context);
    final isHome = currentPath == RoutePaths.home || currentPath == RoutePaths.initial;
    final isPopular = currentPath == RoutePaths.popular;
    final isBangumi = currentPath == RoutePaths.bangumi;

    // 1. 推荐主页：挂载推荐租户全屏视频视窗
    if (isHome) {
      final hasOverlay = ref.watch(
        playerOverlayProvider.select((s) => s.hasAnyOverlay),
      );
      final showRailScrim = ref.watch(
        recommendPlayerProvider.select(
          (state) => !state.isPurePlayback && !state.showControls,
        ),
      ) && !hasOverlay;
      return GlobalTvVideoSurface(expectedOwnerId: 'recommend', showScrim: showRailScrim);
    }

    // 2. 热门视频流页：挂载热门租户全屏视频视窗
    if (isPopular) {
      final hasOverlay = ref.watch(
        playerOverlayProvider.select((s) => s.hasAnyOverlay),
      );
      final showRailScrim = ref.watch(
        popularPlayerProvider.select(
          (state) => !state.isPurePlayback && !state.showControls,
        ),
      ) && !hasOverlay;
      return GlobalTvVideoSurface(expectedOwnerId: 'popular', showScrim: showRailScrim);
    }

    // 3. 番剧专区：严格仅在番剧路由下展示当前番剧海报大图（暗黑半透遮罩）
    if (isBangumi) {
      final coverUrl = bgState.imageUrl;
      if (coverUrl != null && coverUrl.isNotEmpty) {
        return Stack(
          fit: StackFit.expand,
          children: [
            TvImage(imageUrl: coverUrl, fit: BoxFit.cover, isBackground: true),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    tokens.canvas.withValues(alpha: 0.42),
                    tokens.canvas.withValues(alpha: 0.72),
                    tokens.canvas.withValues(alpha: 0.94),
                  ],
                ),
              ),
            ),
          ],
        );
      }
    }

    // 4. 其他所有页面（频道/分区、用户中心、搜索、直播等）：严格保持默认暗色渐变质感底图，杜绝背景跨路由泄漏！
    return const TvAmbientBackground();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final displayMode = ref.watch(topBarDisplayModeProvider);
    final bgState = ref.watch(shellBackgroundProvider);
    final currentPath = widget.state.matchedLocation;
    final isHome = currentPath == RoutePaths.home || currentPath == RoutePaths.initial;
    final isPopular = currentPath == RoutePaths.popular;
    final supportsImmersiveShell = isHome || isPopular;
    // 只有播放器占据全屏的页面（推荐/热门）才支持沉浸态：
    // - index == 0 非沉浸（顶栏完整显示）
    // - index >= 1 / 纯享播放 / 播放控制浮层 沉浸（顶栏完全收起 height=0，零透明占位遮挡）
    // - 番剧/影视/直播/频道/动态/我的/搜索等非全屏播放器页始终非沉浸（顶栏恒显）
    final playerOverlayVisible = ref.watch(
      playerOverlayProvider.select((s) => s.isControlsVisible),
    );
    final hasPlayerOverlay = ref.watch(
      playerOverlayProvider.select((s) => s.hasAnyOverlay),
    );
    final isPurePlayback = isHome
        ? ref.watch(recommendPlayerProvider.select((s) => s.isPurePlayback))
        : (isPopular
            ? ref.watch(popularPlayerProvider.select((s) => s.isPurePlayback))
            : false);
    final isPlaybackImmersive =
        supportsImmersiveShell && (isPurePlayback || hasPlayerOverlay);
    final isHidden =
        supportsImmersiveShell &&
        (isPlaybackImmersive ||
            displayMode == TopBarDisplayMode.hidden ||
            displayMode == TopBarDisplayMode.compact);
    // 右上角头像+时钟严格受两个状态控制：
    // - 顶栏可见 -> full（正常尺寸、可获焦）
    // - 顶栏隐藏且播放器悬浮层可见 -> compact（缩小态、不可获焦）
    // - 两者都隐藏 -> hidden（淡出隐藏、不可获焦）
    final statusMode = resolveTvCornerStatusMode(
      topBarVisible: !isHidden,
      playerOverlayVisible: playerOverlayVisible,
    );
    final motionMedium = resolveTvMotion(context, tokens.motionMedium);
    final headerHeight = isHidden ? 0.0 : 64.0;

    return TvBackRoot(
      allowNativePopWhenUnhandled: false,
      onUnhandledBack: _handleShellUnhandledBack,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        // TV 全屏壳禁止软键盘弹出时压缩 body（否则底部透明区域会露出底层 Activity Window，造成闪白）
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // ================= 1. 纯数据驱动的统一全屏背景层 =================
            Positioned.fill(
              child: AnimatedSwitcher(
                duration: motionMedium,
                switchInCurve: tokens.enterCurve,
                switchOutCurve: tokens.exitCurve,
                child: KeyedSubtree(
                  key: ValueKey(
                    '${widget.state.matchedLocation}_${widget.state.matchedLocation == RoutePaths.bangumi ? bgState.imageUrl : ""}',
                  ),
                  child: _buildBackground(bgState, widget.state.matchedLocation),
                ),
              ),
            ),

            // ================= 2. 界面层: Column([命令栏, child]) =================
            Positioned.fill(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AnimatedContainer(
                    duration: motionMedium,
                    curve: tokens.enterCurve,
                    height: headerHeight,
                    child: ClipRect(
                      clipBehavior: isHidden ? Clip.hardEdge : Clip.none,
                      child: Offstage(
                        offstage: isHidden,
                        child: ExcludeFocus(
                          excluding: isHidden,
                          child: TvTopHeader(
                            currentPath: widget.state.matchedLocation,
                            includeStatusOverlay: false,
                          ),
                        ),
                      ),
                    ),
                  ),

                  Expanded(
                    child: TvFocusGroup(stableKey: 'shell.content', child: widget.child),
                  ),
                ],
              ),
            ),

            // ================= 3. 顶层悬浮状态区（头像 + 时钟，零布局占位） =================
            Positioned(
              top: 0,
              right: 0,
              height: 64,
              child: TvShellStatusOverlay(
                currentPath: widget.state.matchedLocation,
                mode: statusMode,
                interactive: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
