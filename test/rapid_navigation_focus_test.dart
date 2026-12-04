import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bili_tv/core/storage/storage_service.dart';
import 'package:bili_tv/core/services/tv_focus_tracker.dart';
import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/core/tv_ui/tv_ui.dart';
import 'package:bili_tv/features/main/presentation/screens/tv_main_shell.dart';
import 'package:bili_tv/features/main/presentation/providers/nav_rail_focus_provider.dart';
import 'package:bili_tv/features/main/presentation/widgets/tv_top_bar.dart';
import 'package:bili_tv/features/search/presentation/providers/search_provider.dart';
import 'package:bili_tv/features/search/presentation/providers/search_state.dart';
import 'package:bili_tv/features/search/presentation/screens/tv_search_screen.dart';
import 'package:bili_tv/features/user/presentation/providers/auth_provider.dart';
import 'package:bili_tv/features/user/presentation/providers/auth_state.dart';
import 'package:bili_tv/features/user/presentation/screens/tv_user_screen.dart';
import 'package:bili_tv/router/route_paths.dart';

class _StaticAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isCheckingLogin: false,
    isLoggedIn: false,
    qrUrl: 'https://passport.bilibili.com/test_qr',
    qrMessage: '请使用哔哩哔哩手机客户端扫码登录',
  );
}

class _StaticSearchNotifier extends SearchNotifier {
  @override
  SearchState build() => const SearchState(hotWords: ['热门搜索一', '热门搜索二']);
}

void main() {
  testWidgets('rapid history-search route switching keeps focus operable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        storageServiceProvider.overrideWithValue(StorageService(prefs)),
        authProvider.overrideWith(_StaticAuthNotifier.new),
        searchProvider.overrideWith(_StaticSearchNotifier.new),
      ],
    );
    addTearDown(container.dispose);
    TvFocusTracker.init();
    addTearDown(() {
      TvFocusTracker.lostFocusRecoverCallback = null;
      TvFocusTracker.dispose();
    });
    TvFocusTracker.lostFocusRecoverCallback = () {
      final navService = container.read(navRailFocusServiceProvider);
      if (!navService.focusContent()) {
        TvFocusCoordinator.instance.focusTo(TvFocusId.topSearch);
      }
    };

    final router = GoRouter(
      initialLocation: RoutePaths.user,
      routes: [
        ShellRoute(
          builder: (context, state, child) => TvRouteFocusScope(
            stableKey: 'route.shell',
            child: TvMainShell(state: state, child: child),
          ),
          routes: [
            GoRoute(
              path: RoutePaths.search,
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: TvSearchScreen()),
            ),
            GoRoute(
              path: RoutePaths.user,
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: TvUserScreen()),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          builder: TvFocusRoot.wrap(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final searchAction = find.byWidgetPredicate(
      (widget) => widget is TvButton && widget.id == TvFocusId.topSearch,
    );
    await tester.tap(searchAction);
    await tester.tap(searchAction);

    final focusTrail = <String?>[];
    for (var frame = 0; frame < 40; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      focusTrail.add(FocusManager.instance.primaryFocus?.debugLabel);
    }

    expect(
      focusTrail.last,
      'SearchTextField',
      reason:
          '$focusTrail; path=${router.routerDelegate.currentConfiguration.uri}; '
          'search=${find.byType(TvSearchScreen).evaluate().length}; '
          'topbar=${find.byType(TvTopHeader).evaluate().length}; '
          'topSearchCanFocus=${container.read(navRailFocusServiceProvider).searchFocusNode.canRequestFocus}; '
          'topSearchContext=${container.read(navRailFocusServiceProvider).searchFocusNode.context != null}; '
          'ancestors=${_focusAncestors(container.read(navRailFocusServiceProvider).searchFocusNode)}',
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus, isNotNull);
  });
}

String _focusAncestors(FocusNode node) {
  final labels = <String>[];
  FocusNode? cursor = node;
  while (cursor != null) {
    labels.add(
      '${cursor.debugLabel}:can=${cursor.canRequestFocus}:desc=${cursor.descendantsAreFocusable}',
    );
    cursor = cursor.parent;
  }
  return labels.join(' > ');
}
