import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/tv_focus/tv_focus.dart';
import '../features/bangumi/presentation/screens/tv_bangumi_player_screen.dart';
import '../features/bangumi/presentation/screens/tv_bangumi_screen.dart';
import '../features/bangumi/presentation/screens/tv_cinema_screen.dart';
import '../features/channel/presentation/screens/tv_channel_screen.dart';
import '../features/dynamics/data/models/dynamic_feed_model.dart';
import '../features/dynamics/presentation/screens/tv_dynamic_detail_screen.dart';
import '../features/dynamics/presentation/screens/tv_dynamics_screen.dart';
import '../features/home/presentation/screens/tv_home_screen.dart';
import '../features/live/data/models/live_room_item_model.dart';
import '../features/live/presentation/screens/tv_live_player_screen.dart';
import '../features/live/presentation/screens/tv_live_screen.dart';
import '../features/main/presentation/screens/tv_main_shell.dart';
import '../features/player/presentation/screens/tv_player_screen.dart';
import '../features/popular/presentation/screens/tv_popular_screen.dart';
import '../features/search/presentation/screens/tv_search_screen.dart';
import '../features/settings/presentation/screens/tv_settings_screen.dart';
import '../features/user/presentation/screens/tv_login_screen.dart';
import '../features/user/presentation/screens/tv_user_screen.dart';
import 'route_paths.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');
final GlobalKey<NavigatorState> _shellNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'shell');

/// 全局路由配置 Provider
final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: RoutePaths.home,
    redirect: (context, state) {
      final path = state.uri.path;
      // 深度链接重定向兼容：支持 bili://player/BVxxxx 或 /BVxxxx 直接导向播放器
      if (path.length > 3 && (path.startsWith('/BV') || path.startsWith('/bv'))) {
        return RoutePaths.playerWithBvid(path.substring(1));
      }
      return null;
    },
    routes: [
      // 顶级重定向
      GoRoute(path: RoutePaths.initial, redirect: (context, state) => RoutePaths.home),

      // 带有 TV 侧边栏的页面集合 (ShellRoute)
      ShellRoute(
        navigatorKey: _shellNavigatorKey,
        builder: (context, state, child) {
          return TvRouteFocusScope(
            stableKey: 'route.shell',
            child: TvMainShell(state: state, child: child),
          );
        },
        routes: [
          GoRoute(
            path: RoutePaths.home,
            pageBuilder: (context, state) => const NoTransitionPage(child: TvHomeScreen()),
          ),
          GoRoute(
            path: RoutePaths.popular,
            pageBuilder: (context, state) => const NoTransitionPage(child: TvPopularScreen()),
          ),
          GoRoute(
            path: RoutePaths.channel,
            pageBuilder: (context, state) => const NoTransitionPage(child: TvChannelScreen()),
          ),
          GoRoute(path: RoutePaths.partition, redirect: (context, state) => RoutePaths.channel),
          GoRoute(
            path: RoutePaths.live,
            pageBuilder: (context, state) => const NoTransitionPage(child: TvLiveScreen()),
          ),
          GoRoute(
            path: RoutePaths.dynamics,
            pageBuilder: (context, state) => const NoTransitionPage(child: TvDynamicsScreen()),
          ),
          GoRoute(
            path: RoutePaths.bangumi,
            pageBuilder: (context, state) => const NoTransitionPage(child: TvBangumiScreen()),
          ),
          GoRoute(
            path: RoutePaths.cinema,
            pageBuilder: (context, state) => const NoTransitionPage(child: TvCinemaScreen()),
          ),
          GoRoute(
            path: RoutePaths.search,
            pageBuilder: (context, state) => const NoTransitionPage(child: TvSearchScreen()),
          ),
          GoRoute(
            path: RoutePaths.user,
            pageBuilder: (context, state) => const NoTransitionPage(child: TvUserScreen()),
          ),
          GoRoute(
            path: RoutePaths.settings,
            pageBuilder: (context, state) => const NoTransitionPage(child: TvSettingsScreen()),
          ),
        ],
      ),

      // 独立动态详情页（左侧完整正文与多图画廊 + 右侧常驻只读评论区）
      GoRoute(
        path: RoutePaths.dynamicDetail,
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          final initialItem = state.extra as DynamicFeedItem?;
          return NoTransitionPage(
            child: TvRouteFocusScope(
              stableKey: 'route.dynamic.detail.$id',
              child: TvDynamicDetailScreen(
                dynamicId: id,
                initialItem: initialItem,
              ),
            ),
          );
        },
      ),

      // 独立扫码登录路由（脱离顶栏 Shell，返回即回到原页面）
      GoRoute(
        path: RoutePaths.login,
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) => const NoTransitionPage(
          child: TvRouteFocusScope(stableKey: 'route.login', child: TvLoginScreen()),
        ),
      ),

      // 全屏播放器独立路由（脱离侧边栏，NoTransitionPage 杜绝 MaterialPage 白屏转场）
      GoRoute(
        path: RoutePaths.player,
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) {
          final bvid = state.pathParameters['bvid'] ?? '';
          final coverUrl = state.extra is String ? state.extra as String : null;
          return NoTransitionPage(
            child: TvRouteFocusScope(
              stableKey: 'route.player.$bvid',
              child: TvPlayerScreen(bvid: bvid, coverUrl: coverUrl),
            ),
          );
        },
      ),

      // 全屏番剧播放器独立路由（脱离侧边栏）
      GoRoute(
        path: RoutePaths.bangumiPlayer,
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) {
          final seasonIdStr = state.pathParameters['seasonId'] ?? '0';
          final seasonId = int.tryParse(seasonIdStr) ?? 0;
          return NoTransitionPage(
            child: TvRouteFocusScope(
              stableKey: 'route.bangumi.player.$seasonId',
              child: TvBangumiPlayerScreen(seasonId: seasonId),
            ),
          );
        },
      ),

      // 全屏直播播放器独立路由（脱离侧边栏）
      GoRoute(
        path: RoutePaths.livePlayer,
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) {
          final roomIdStr = state.pathParameters['roomId'] ?? '0';
          final roomId = int.tryParse(roomIdStr) ?? 0;
          final room = state.extra as LiveRoomItemModel?;
          return NoTransitionPage(
            child: TvRouteFocusScope(
              stableKey: 'route.live.player.$roomId',
              child: TvLivePlayerScreen(roomId: roomId, room: room),
            ),
          );
        },
      ),
    ],
  );
});
