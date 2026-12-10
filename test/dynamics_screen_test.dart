import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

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
  @override
  Future<DynamicsFeedState> build() async {
    return const DynamicsFeedState(
      offset: 'next',
      hasMore: true,
      items: [
        DynamicFeedItem(
          id: 'text-1',
          type: 'DYNAMIC_TYPE_WORD',
          kind: DynamicCardKind.text,
          author: DynamicAuthor(mid: 1001, name: '图文 UP 主', pubTime: '5 分钟前'),
          description: '这是一条用于验证遥控器焦点与展开状态的大屏动态正文。',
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
      ],
    );
  }
}

void main() {
  testWidgets('top bar enters dynamics and text card keeps stable focus', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith(_StaticAuthNotifier.new),
          dynamicsFeedProvider.overrideWith(_StaticDynamicsNotifier.new),
        ],
        child: MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: Column(
              children: [
                const TvTopHeader(currentPath: RoutePaths.dynamics),
                const Expanded(child: TvDynamicsScreen()),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));

    expect(find.text('动态'), findsWidgets);
    expect(find.text('最新关注'), findsOneWidget);
    expect(find.text('图文 UP 主'), findsOneWidget);

    TvFocusCoordinator.instance.focusTo(TvFocusId.navDynamics);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'CategoryBarDynamicsTab');

    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();

    final textCard = tester.widget<TvMaterialInteractiveSurface>(
      find.byWidgetPredicate(
        (widget) =>
            widget is TvMaterialInteractiveSurface && widget.stableKey == 'dynamics.card.text-1',
      ),
    );
    expect(textCard.focusNode?.hasFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump(const Duration(milliseconds: 260));
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'DynamicsCard_text-1');
    expect(find.text('OK 收起'), findsOneWidget);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'CategoryBarDynamicsTab');

    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();
    // 点击已选中顶栏项保持焦点在顶栏，不自动转入正文
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'CategoryBarDynamicsTab');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(textCard.focusNode?.hasFocus, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
