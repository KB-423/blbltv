import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/player/global_player_manager.dart';
import '../../../../core/theme/tv_theme.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../router/route_paths.dart';
import '../../../../widgets/tv_image.dart';
import '../providers/nav_rail_focus_provider.dart';
import '../providers/shell_background_provider.dart';
import '../widgets/global_tv_video_surface.dart';
import '../widgets/tv_top_bar.dart';

/// TV 主框架 Shell，纯净分层架构：
/// 1. Stack 底层：纯数据驱动的背景层 (全局单例播放器视窗 / Tab 指定底图 / 默认暗色底图)
/// 2. Stack 上层：Positioned.fill(Column(["头栏", "分类栏", Expanded(child)]))
/// 3. 全量动效编排：头栏进入 compact 或 hidden 模式时，分类栏 AnimatedSize 坍缩至 0，
///    下方 Expanded(child) 伴随 Curves.easeOutCubic 丝滑平滑上移！
class TvMainShell extends ConsumerStatefulWidget {
  final Widget child;
  final GoRouterState state;

  const TvMainShell({
    super.key,
    required this.child,
    required this.state,
  });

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
    if (path == RoutePaths.live) return TvFocusId.navLive;
    if (path == RoutePaths.popular) return TvFocusId.navPopular;
    if (path == RoutePaths.channel || path == RoutePaths.partition) {
      return TvFocusId.navChannel;
    }
    if (path == RoutePaths.bangumi) return TvFocusId.navBangumi;
    return TvFocusId.navRecommend;
  }

  bool _handleShellUnhandledBack() {
    final displayMode = ref.read(topBarDisplayModeProvider);
    final currentPath = widget.state.matchedLocation;

    // 1. 若顶栏当前处于隐藏或精简模式，恢复全显并交接焦点回对应分类 Tab
    if (displayMode != TopBarDisplayMode.full) {
      TvFocusCoordinator.instance.focusTo(
        _navIdForPath(currentPath),
        waitNextFrame: true,
        beforeFocus: () =>
            ref.read(topBarDisplayModeProvider.notifier).showFull(),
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
      TvFocusCoordinator.instance.focusTo(
        TvFocusId.navRecommend,
        waitNextFrame: true,
      );
      return true;
    }

    // 4. 已在推荐页顶栏：若处于退出窗口内，先硬停播并释放全局播放器再退出应用
    if (_isReadyToExit) {
      _exitResetTimer?.cancel();
      ref
          .read(globalPlayerManagerProvider.notifier)
          .stopAndDisposeForExit()
          .whenComplete(() {
        SystemNavigator.pop();
      });
      return true;
    }

    // 首次按返回提示并开启 2 秒退出窗口
    _exitResetTimer?.cancel();
    setState(() => _isReadyToExit = true);
    if (mounted) {
      ScaffoldMessenger.of(context).removeCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('再按一次返回键退出'),
          duration: Duration(seconds: 2),
        ),
      );
    }
    _exitResetTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() => _isReadyToExit = false);
      }
    });
    return true;
  }

  Widget _buildBackground(ShellBackgroundState bgState, String currentPath) {
    final isHome = currentPath == RoutePaths.home ||
        currentPath == RoutePaths.initial;
    final isPopular = currentPath == RoutePaths.popular;
    final isBangumi = currentPath == RoutePaths.bangumi;

    // 1. 推荐主页：挂载推荐租户全屏视频视窗
    if (isHome) {
      return const GlobalTvVideoSurface(expectedOwnerId: 'recommend');
    }

    // 2. 热门视频流页：挂载热门租户全屏视频视窗
    if (isPopular) {
      return const GlobalTvVideoSurface(expectedOwnerId: 'popular');
    }

    // 3. 番剧专区：严格仅在番剧路由下展示当前番剧海报大图（暗黑半透遮罩）
    if (isBangumi) {
      final coverUrl = bgState.imageUrl;
      if (coverUrl != null && coverUrl.isNotEmpty) {
        return Stack(
          fit: StackFit.expand,
          children: [
            TvImage(
              imageUrl: coverUrl,
              fit: BoxFit.cover,
              isBackground: true,
            ),
            Container(
              color: Colors.black.withValues(alpha: 0.72),
            ),
          ],
        );
      }
    }

    // 4. 其他所有页面（频道/分区、用户中心、搜索、直播等）：严格保持默认暗色渐变质感底图，杜绝背景跨路由泄漏！
    return const _DefaultDarkBackground();
  }

  @override
  Widget build(BuildContext context) {
    final displayMode = ref.watch(topBarDisplayModeProvider);
    final bgState = ref.watch(shellBackgroundProvider);
    final isCompactOrHidden = displayMode != TopBarDisplayMode.full;
    final isHidden = displayMode == TopBarDisplayMode.hidden;

    return TvBackRoot(
      allowNativePopWhenUnhandled: false,
      onUnhandledBack: _handleShellUnhandledBack,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // ================= 1. 纯数据驱动的统一全屏背景层 =================
            Positioned.fill(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: KeyedSubtree(
                  key: ValueKey(
                    '${widget.state.matchedLocation}_${widget.state.matchedLocation == RoutePaths.bangumi ? bgState.imageUrl : ""}',
                  ),
                  child: _buildBackground(bgState, widget.state.matchedLocation),
                ),
              ),
            ),

            // ================= 2. 界面层: Column([头栏, 分类栏, child]) =================
            Positioned.fill(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // "头栏" (第一行：搜索、账号、时间等)
                  AnimatedSize(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: isHidden
                        ? const SizedBox(width: double.infinity, height: 0)
                        : TvTopHeader(currentPath: widget.state.matchedLocation),
                  ),

                  // "分类栏" (第二行：直播、推荐、热门等分类 Tab)
                  // 当进入 compact 或 hidden 模式时，高度在 280ms 内连续坍缩至 0，
                  // 驱动下方的 Expanded(child) 伴随 Curves.easeOutCubic 平滑向上升起！
                  AnimatedSize(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: isCompactOrHidden
                        ? const SizedBox(width: double.infinity, height: 0)
                        : TvCategoryBar(
                            currentPath: widget.state.matchedLocation,
                          ),
                  ),

                  // child 的布局 (随着上方 AnimatedSize 动态坍缩，平滑向上移动拉伸！)
                  Expanded(
                    child: TvFocusGroup(
                      child: widget.child,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 默认 TV 暗色渐变质感底图
class _DefaultDarkBackground extends StatelessWidget {
  const _DefaultDarkBackground();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: TvTheme.tvBackground,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF131524),
            Color(0xFF0C0D14),
            Color(0xFF090A0F),
          ],
          stops: [0.0, 0.45, 1.0],
        ),
      ),
    );
  }
}
