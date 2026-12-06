import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bili_tv/core/player/playback_session.dart';
import 'package:bili_tv/core/storage/storage_service.dart';
import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/core/tv_ui/tv_ui.dart';
import 'package:bili_tv/router/route_paths.dart';
import 'package:bili_tv/features/main/presentation/providers/nav_rail_focus_provider.dart';
import 'package:bili_tv/features/main/presentation/providers/shell_background_provider.dart';
import 'package:bili_tv/features/main/presentation/screens/tv_main_shell.dart';
import 'package:bili_tv/features/main/presentation/widgets/tv_top_bar.dart';
import 'package:bili_tv/features/user/presentation/providers/auth_provider.dart';
import 'package:bili_tv/features/user/presentation/providers/auth_state.dart';

void main() {
  group('PlaybackSession Model Tests', () {
    test('creates PlaybackSession with snapshot bytes and position', () {
      final session = PlaybackSession(
        sessionId: 'test_session_1',
        videoUrl: 'https://example.com/video.m4s',
        audioUrl: 'https://example.com/audio.m4s',
        coverUrl: 'https://example.com/cover.jpg',
        lastPosition: const Duration(seconds: 45),
        lastFrameBytes: Uint8List.fromList([1, 2, 3, 4]),
      );

      expect(session.sessionId, 'test_session_1');
      expect(session.lastPosition, const Duration(seconds: 45));
      expect(session.lastFrameBytes, isNotNull);
      expect(session.lastFrameBytes!.length, 4);
    });
  });

  group('ShellBackgroundProvider Tests', () {
    test('transitions between player, image, and defaultDark correctly', () {
      final container = ProviderContainer();
      expect(
        container.read(shellBackgroundProvider).type,
        ShellBackgroundType.defaultDark,
      );

      container
          .read(shellBackgroundProvider.notifier)
          .showImage('https://img.com/pic.jpg');
      expect(
        container.read(shellBackgroundProvider).type,
        ShellBackgroundType.image,
      );
      expect(
        container.read(shellBackgroundProvider).imageUrl,
        'https://img.com/pic.jpg',
      );

      container.read(shellBackgroundProvider.notifier).showDefaultDark();
      expect(
        container.read(shellBackgroundProvider).type,
        ShellBackgroundType.defaultDark,
      );

      container.read(shellBackgroundProvider.notifier).showPlayer();
      expect(
        container.read(shellBackgroundProvider).type,
        ShellBackgroundType.player,
      );

      container.dispose();
    });
  });

  group('TvMainShell Layout & Animated Collapse Tests', () {
    test(
      'stale pages cannot unregister the current content focus callback',
      () {
        final container = ProviderContainer();
        addTearDown(container.dispose);
        final service = container.read(navRailFocusServiceProvider);

        final staleToken = service.registerContentFocusCallback(() => false);
        final currentToken = service.registerContentFocusCallback(() => true);
        service.unregisterContentFocusCallback(staleToken);

        expect(service.focusContent(), isTrue);

        service.unregisterContentFocusCallback(currentToken);
        expect(service.focusContent(), isFalse);
      },
    );

    testWidgets(
      'search and history back return to their selected top bar action',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storageService = StorageService(prefs);
        final container = ProviderContainer(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            authProvider.overrideWith(
              () =>
                  _StaticAuthNotifier(const AuthState(isCheckingLogin: false)),
            ),
          ],
        );
        final searchContentNode = FocusNode(debugLabel: 'route.Search Content');
        final historyContentNode = FocusNode(
          debugLabel: 'route.History Content',
        );
        addTearDown(searchContentNode.dispose);
        addTearDown(historyContentNode.dispose);

        Widget routeContent(String label) {
          return TvFocusable(
            stableKey: 'route.$label',
            focusNode: label == 'Search Content'
                ? searchContentNode
                : historyContentNode,
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: 320, height: 80, child: Text(label)),
            ),
          );
        }

        final router = GoRouter(
          initialLocation: RoutePaths.search,
          routes: [
            ShellRoute(
              builder: (context, state, child) =>
                  TvMainShell(state: state, child: child),
              routes: [
                GoRoute(
                  path: RoutePaths.search,
                  builder: (context, state) => routeContent('Search Content'),
                ),
                GoRoute(
                  path: RoutePaths.user,
                  builder: (context, state) => routeContent('History Content'),
                ),
              ],
            ),
          ],
        );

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
        searchContentNode.requestFocus();
        await tester.pump();
        expect(
          FocusManager.instance.primaryFocus?.debugLabel,
          contains('route.Search Content'),
        );

        await tester.binding.handlePopRoute();
        await tester.pump();
        expect(
          FocusManager.instance.primaryFocus?.debugLabel,
          'TopSearchAction',
        );

        router.go(RoutePaths.user);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        historyContentNode.requestFocus();
        await tester.pump();
        expect(
          FocusManager.instance.primaryFocus?.debugLabel,
          contains('route.History Content'),
        );

        await tester.binding.handlePopRoute();
        await tester.pump();
        expect(
          FocusManager.instance.primaryFocus?.debugLabel,
          'TopHistoryAction',
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        container.dispose();
      },
    );

    testWidgets('selected top bar actions keep the same layout width', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      Widget header(String path) {
        return ProviderScope(
          overrides: [
            authProvider.overrideWith(
              () =>
                  _StaticAuthNotifier(const AuthState(isCheckingLogin: false)),
            ),
          ],
          child: MaterialApp(
            builder: TvFocusRoot.wrap(),
            home: Scaffold(
              backgroundColor: Colors.transparent,
              body: TvTopHeader(currentPath: path),
            ),
          ),
        );
      }

      Finder action(TvFocusId id) => find.byWidgetPredicate(
        (widget) => widget is TvButton && widget.id == id,
      );
      Finder category(TvFocusId id) => find.byWidgetPredicate(
        (widget) => widget is TvTab && widget.id == id,
      );

      await tester.pumpWidget(header(RoutePaths.home));
      await tester.pump(const Duration(milliseconds: 300));
      final homeSearch = tester.getRect(action(TvFocusId.topSearch));
      final homeHistory = tester.getRect(action(TvFocusId.topHistory));
      final homeAvatar = tester.getRect(action(TvFocusId.topAvatar));
      final homeRecommendCategory = tester.getRect(
        category(TvFocusId.navRecommend),
      );
      final homePopularCategory = tester.getRect(
        category(TvFocusId.navPopular),
      );
      final homeLiveCategory = tester.getRect(category(TvFocusId.navLive));

      await tester.pumpWidget(header(RoutePaths.search));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getRect(action(TvFocusId.topSearch)), homeSearch);
      expect(tester.getRect(action(TvFocusId.topHistory)), homeHistory);
      expect(tester.getRect(action(TvFocusId.topAvatar)), homeAvatar);
      expect(
        tester.getRect(category(TvFocusId.navRecommend)),
        homeRecommendCategory,
      );
      expect(
        tester.getRect(category(TvFocusId.navPopular)),
        homePopularCategory,
      );
      expect(tester.getRect(category(TvFocusId.navLive)), homeLiveCategory);

      await tester.pumpWidget(header(RoutePaths.popular));
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        tester.getRect(category(TvFocusId.navRecommend)),
        homeRecommendCategory,
      );
      expect(
        tester.getRect(category(TvFocusId.navPopular)),
        homePopularCategory,
      );
      expect(tester.getRect(category(TvFocusId.navLive)), homeLiveCategory);

      await tester.pumpWidget(header(RoutePaths.user));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getRect(action(TvFocusId.topSearch)), homeSearch);
      expect(tester.getRect(action(TvFocusId.topHistory)), homeHistory);
      expect(tester.getRect(action(TvFocusId.topAvatar)), homeAvatar);
    });

    testWidgets(
      'navigation Down enters the content region on the first keydown',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final container = ProviderContainer(
          overrides: [
            storageServiceProvider.overrideWithValue(StorageService(prefs)),
            authProvider.overrideWith(
              () =>
                  _StaticAuthNotifier(const AuthState(isCheckingLogin: false)),
            ),
          ],
        );
        final contentNode = FocusNode(debugLabel: 'nav.region.content');
        addTearDown(contentNode.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              builder: TvFocusRoot.wrap(),
              home: Scaffold(
                body: Column(
                  children: [
                    const TvTopHeader(currentPath: RoutePaths.home),
                    Expanded(
                      child: TvFocusGroup(
                        id: TvFocusId.regionHomeRail,
                        child: Align(
                          alignment: Alignment.topLeft,
                          child: TvFocusable(
                            stableKey: 'nav.region.content',
                            focusNode: contentNode,
                            isEntry: true,
                            child: const SizedBox(width: 320, height: 80),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        TvFocusCoordinator.instance.focusTo(TvFocusId.navRecommend);
        await tester.pump();
        await tester.pump();
        expect(
          container
              .read(navRailFocusServiceProvider)
              .recommendFocusNode
              .hasFocus,
          isTrue,
        );

        await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
        expect(contentNode.hasFocus, isTrue);
        await tester.pump(const Duration(milliseconds: 500));
        expect(contentNode.hasFocus, isTrue);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
        expect(contentNode.hasFocus, isTrue);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        container.dispose();
      },
    );

    testWidgets(
      'navigation Down hands focus to the registered content target',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final container = ProviderContainer(
          overrides: [
            storageServiceProvider.overrideWithValue(StorageService(prefs)),
            authProvider.overrideWith(
              () =>
                  _StaticAuthNotifier(const AuthState(isCheckingLogin: false)),
            ),
          ],
        );
        final contentNode = FocusNode(debugLabel: 'nav.handoff.content');
        addTearDown(contentNode.dispose);
        container
            .read(navRailFocusServiceProvider)
            .registerContentFocusCallback(() {
              contentNode.requestFocus();
              return true;
            });

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              builder: TvFocusRoot.wrap(),
              home: Scaffold(
                body: Column(
                  children: [
                    const TvTopHeader(currentPath: RoutePaths.home),
                    TvFocusable(
                      stableKey: 'nav.handoff.content',
                      focusNode: contentNode,
                      child: const SizedBox(width: 320, height: 80),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        TvFocusCoordinator.instance.focusTo(TvFocusId.navRecommend);
        await tester.pump();
        await tester.pump();
        expect(
          container
              .read(navRailFocusServiceProvider)
              .recommendFocusNode
              .hasFocus,
          isTrue,
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();

        expect(contentNode.hasFocus, isTrue);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        container.dispose();
      },
    );

    testWidgets(
      'renders one command bar and preserves the focused nav node in compact mode',
      (tester) async {
        tester.view.physicalSize = const Size(960, 540);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storageService = StorageService(prefs);

        final router = GoRouter(
          initialLocation: '/home',
          routes: [
            ShellRoute(
              builder: (context, state, child) =>
                  TvMainShell(state: state, child: child),
              routes: [
                GoRoute(
                  path: '/home',
                  builder: (context, state) => const SizedBox(
                    key: Key('home_child_content'),
                    child: Text('Home Content'),
                  ),
                ),
              ],
            ),
          ],
        );

        final container = ProviderContainer(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            authProvider.overrideWith(
              () =>
                  _StaticAuthNotifier(const AuthState(isCheckingLogin: false)),
            ),
          ],
        );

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
        await tester.pump(const Duration(milliseconds: 300));

        // 验证单一命令栏、主分类入口与页面内容均展示。
        expect(find.byType(TvTopHeader), findsOneWidget);
        expect(find.byType(TvCategoryBar), findsNothing);
        expect(find.byKey(const Key('home_child_content')), findsOneWidget);
        expect(find.text('推荐'), findsOneWidget);
        expect(find.text('搜索'), findsOneWidget);
        expect(find.text('历史'), findsOneWidget);
        expect(find.text('BILI TV'), findsNothing);
        expect(
          find.descendant(
            of: find.byType(TvTopHeader),
            matching: find.byIcon(Icons.play_arrow_rounded),
          ),
          findsNothing,
        );

        // 先落焦「推荐」，切换 compact 后必须保持同一 FocusNode。
        TvFocusCoordinator.instance.focusTo(TvFocusId.navRecommend);
        await tester.pump();
        await tester.pump();
        final focusedBeforeCompact = FocusManager.instance.primaryFocus;
        expect(focusedBeforeCompact, isNotNull);

        container.read(topBarDisplayModeProvider.notifier).showCompact();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(TvTopHeader), findsOneWidget);
        expect(find.byType(TvCategoryBar), findsNothing);
        expect(find.text('BILI TV'), findsNothing);
        // 缩略态下左侧主导航与工具按钮在动画下收起（opacity = 0），仅保留右侧头像与时间
        final navOpacity = tester.widget<AnimatedOpacity>(
          find.descendant(
            of: find.byType(TvTopHeader),
            matching: find.byType(AnimatedOpacity),
          ),
        );
        expect(navOpacity.opacity, 0.0);
        expect(find.byKey(const Key('home_child_content')), findsOneWidget);

        // 恢复展开后可立即重落焦同一 FocusNode
        container.read(topBarDisplayModeProvider.notifier).showFull();
        await tester.pump(const Duration(milliseconds: 300));
        TvFocusCoordinator.instance.focusTo(TvFocusId.navRecommend);
        await tester.pump();
        expect(FocusManager.instance.primaryFocus, same(focusedBeforeCompact));
        expect(focusedBeforeCompact!.hasFocus, isTrue);

        // hidden 才卸载命令栏，页面内容保持挂载。
        container.read(topBarDisplayModeProvider.notifier).hide();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(TvTopHeader), findsNothing);
        expect(find.byKey(const Key('home_child_content')), findsOneWidget);

        container.dispose();
      },
    );
  });
}

class _StaticAuthNotifier extends AuthNotifier {
  _StaticAuthNotifier(this._value);

  final AuthState _value;

  @override
  AuthState build() => _value;
}
