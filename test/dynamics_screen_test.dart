import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/core/tv_ui/tv_ui.dart';
import 'package:bili_tv/features/dynamics/data/models/dynamic_feed_model.dart';
import 'package:bili_tv/features/dynamics/presentation/providers/dynamics_provider.dart';
import 'package:bili_tv/features/dynamics/presentation/screens/tv_dynamics_screen.dart';
import 'package:bili_tv/features/main/presentation/widgets/tv_top_bar.dart';
import 'package:bili_tv/features/user/presentation/providers/auth_provider.dart';
import 'package:bili_tv/features/user/presentation/providers/auth_state.dart';
import 'package:bili_tv/models/user/user_info_model.dart';
import 'package:bili_tv/router/route_paths.dart';

class _StaticAuthNotifier extends AuthNotifier {
  @override
  AuthState build() {
    return const AuthState(
      isCheckingLogin: false,
      isLoggedIn: true,
      user: UserInfoModel(mid: 2233, uname: '大屏用户', face: '', isLogin: true),
    );
  }
}

class _StaticDynamicsNotifier extends DynamicsFeedNotifier {
  int? lastSelectedHostMid;

  static const _allItems = [
    DynamicFeedItem(
      id: 'text-1',
      type: 'DYNAMIC_TYPE_WORD',
      kind: DynamicCardKind.text,
      author: DynamicAuthor(mid: 1001, name: '图文 UP 主', pubTime: '5 分钟前'),
      description: '这是一条用于验证遥控器焦点与详情页跳转的大屏动态正文。',
      commentCount: 3,
      forwardCount: 2,
      likeCount: 18,
    ),
    DynamicFeedItem(
      id: 'video-2',
      type: 'DYNAMIC_TYPE_AV',
      kind: DynamicCardKind.video,
      author: DynamicAuthor(mid: 1002, name: '视频 UP 主'),
      description: '分享了一个新视频',
      video: DynamicVideoAttachment(
        bvid: 'BV1TestDynamic',
        title: '测试视频',
        cover: 'https://example.com/video-cover.jpg',
        durationText: '08:20',
      ),
    ),
    DynamicFeedItem(
      id: 'fwd-video-3',
      type: 'DYNAMIC_TYPE_FORWARD',
      kind: DynamicCardKind.forward,
      author: DynamicAuthor(mid: 1001, name: '图文 UP 主'),
      description: '转发了一个好视频',
      originalItem: DynamicFeedItem(
        id: 'orig-v',
        type: 'DYNAMIC_TYPE_AV',
        kind: DynamicCardKind.video,
        author: DynamicAuthor(mid: 1003, name: '原视频 UP'),
        video: DynamicVideoAttachment(
          bvid: 'BV1FwdVideo',
          title: '被转发视频',
          cover: 'https://example.com/fwd.jpg',
          durationText: '04:00',
        ),
      ),
    ),
  ];

  @override
  Future<DynamicsFeedState> build() async {
    return const DynamicsFeedState(
      offset: 'next',
      hasMore: true,
      upList: [
        DynamicUpPortalItem(mid: 1001, uname: '图文 UP 主', hasUpdate: true),
        DynamicUpPortalItem(mid: 1002, uname: '视频 UP 主', hasUpdate: false),
      ],
      items: _allItems,
    );
  }

  @override
  Future<void> selectUp(int? hostMid) async {
    lastSelectedHostMid = hostMid;
    final current = state.value;
    if (current == null) return;
    final filtered = hostMid == null
        ? _allItems
        : _allItems.where((it) => it.author?.mid == hostMid).toList();
    state = AsyncData(
      current.copyWith(selectedHostMid: hostMid, items: filtered, isSwitchingUp: false),
    );
  }
}

void main() {
  testWidgets(
    'supports topbar handoff, UP filter rail, detail navigation, and forwarded video playback routing',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      String? lastPushedPath;
      final notifier = _StaticDynamicsNotifier();
      final router = GoRouter(
        initialLocation: RoutePaths.dynamics,
        routes: [
          GoRoute(
            path: RoutePaths.dynamics,
            builder: (context, state) => Scaffold(
              body: Column(
                children: const [
                  TvTopHeader(currentPath: RoutePaths.dynamics),
                  Expanded(child: TvDynamicsScreen()),
                ],
              ),
            ),
          ),
          GoRoute(
            path: RoutePaths.dynamicDetail,
            builder: (context, state) {
              lastPushedPath = state.uri.path;
              return Scaffold(body: Text('DETAIL:${state.pathParameters['id']}'));
            },
          ),
          GoRoute(
            path: RoutePaths.player,
            builder: (context, state) {
              lastPushedPath = state.uri.path;
              return Scaffold(body: Text('PLAYER:${state.pathParameters['bvid']}'));
            },
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authProvider.overrideWith(_StaticAuthNotifier.new),
            dynamicsFeedProvider.overrideWith(() => notifier),
          ],
          child: MaterialApp.router(
            builder: TvFocusRoot.wrap(),
            routerConfig: router,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));

      expect(find.text('关注 UP'), findsOneWidget);
      expect(find.text('全部关注'), findsWidgets);

      // 顶栏 Down 进入右侧第一条动态卡
      TvFocusCoordinator.instance.focusTo(TvFocusId.navDynamics);
      await tester.pump();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'CategoryBarDynamicsTab');

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      final textCard = tester.widget<TvMaterialInteractiveSurface>(
        find.byWidgetPredicate(
          (w) => w is TvMaterialInteractiveSurface && w.stableKey == 'dynamics.card.text-1',
        ),
      );
      expect(textCard.focusNode?.hasFocus, isTrue);

      // Left 进入左侧 UP 筛选栏，Down 选中「图文 UP 主」并按 OK 筛选
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      expect(notifier.lastSelectedHostMid, 1001);

      // Right 回到右侧动态流
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(FocusManager.instance.primaryFocus?.debugLabel, contains('DynamicsCard_'));

      // Up 返回顶栏「动态」
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'CategoryBarDynamicsTab');

      // Down 回到 text-1 并按 OK 跳转至独立详情页
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(lastPushedPath, '/dynamics/detail/text-1');

      // 返回动态列表后，点击「转发视频」卡片应直达播放器（无评论页）
      router.pop();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(lastPushedPath, '/player/BV1FwdVideo');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );
}
