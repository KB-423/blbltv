import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bili_tv/core/player/player_overlay_state.dart';
import 'package:bili_tv/core/storage/storage_service.dart';
import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/features/bangumi/data/models/bangumi_episode_model.dart';
import 'package:bili_tv/features/bangumi/presentation/providers/bangumi_player_provider.dart';
import 'package:bili_tv/features/bangumi/presentation/providers/bangumi_player_state.dart';
import 'package:bili_tv/features/bangumi/presentation/screens/tv_bangumi_player_screen.dart';
import 'package:bili_tv/features/live/presentation/providers/live_player_provider.dart';
import 'package:bili_tv/features/live/presentation/providers/live_player_state.dart';
import 'package:bili_tv/features/live/presentation/screens/tv_live_player_screen.dart';
import 'package:bili_tv/features/main/presentation/screens/tv_main_shell.dart';
import 'package:bili_tv/features/main/presentation/widgets/tv_top_bar.dart';
import 'package:bili_tv/features/player/presentation/providers/player_provider.dart';
import 'package:bili_tv/features/player/presentation/providers/player_state.dart';
import 'package:bili_tv/features/player/presentation/screens/tv_player_screen.dart';
import 'package:bili_tv/features/player/presentation/ugc/tv_ugc_player.dart';
import 'package:bili_tv/features/player/presentation/ugc/tv_ugc_player_contract.dart';
import 'package:bili_tv/features/user/presentation/providers/auth_provider.dart';
import 'package:bili_tv/features/user/presentation/providers/auth_state.dart';
import 'package:bili_tv/models/video/play_url_model.dart';
import 'package:bili_tv/router/route_paths.dart';

class _StaticAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(isCheckingLogin: false);
}

class _FakePlayerNotifier extends PlayerNotifier {
  _FakePlayerNotifier(super.bvid);

  @override
  PlayerState build() {
    return const PlayerState(
      bvid: 'BVcorner1',
      title: '角标同步测试视频',
      isLoading: false,
      isPlaying: true,
      showControls: false,
      currentQn: 80,
      duration: Duration(minutes: 5),
      position: Duration(seconds: 30),
      qualities: [
        VideoQualityItem(qn: 80, desc: '1080P 高清'),
        VideoQualityItem(qn: 64, desc: '720P 高清'),
      ],
    );
  }

  @override
  void hideControls() {
    state = state.copyWith(showControls: false);
  }

  @override
  void pauseAndStopAudio() {}

  @override
  void disposePlayer() {}
}

class _FakeBangumiNotifier extends BangumiPlayerNotifier {
  _FakeBangumiNotifier(super.seasonId);

  @override
  BangumiPlayerState build() {
    return const BangumiPlayerState(
      seasonId: 2001,
      seasonTitle: '番剧角标同步测试',
      currentEpIndex: 0,
      isLoading: false,
      isPlaying: true,
      showControls: false,
      duration: Duration(minutes: 24),
      position: Duration(minutes: 2),
      currentQn: 80,
      qualities: [VideoQualityItem(qn: 80, desc: '1080P 高清')],
      episodes: [
        BangumiEpisodeModel(
          id: 1,
          bvid: 'BVepCorner1',
          cid: 2001,
          title: '第1话',
          longTitle: '序章',
          duration: 1440,
        ),
      ],
    );
  }

  @override
  void hideControls() {
    state = state.copyWith(showControls: false);
  }

  @override
  void pauseAndStopAudio() {}

  @override
  void disposePlayer() {}
}

class _FakeLiveNotifier extends LivePlayerNotifier {
  _FakeLiveNotifier(super.roomId);

  @override
  LivePlayerState build() {
    return const LivePlayerState(
      roomId: 77777,
      title: '直播角标同步测试',
      uname: '测试主播',
      onlineCount: '3.2万',
      isLoading: false,
      isPlaying: true,
      showControls: false,
    );
  }

  @override
  void pauseAndStopAudio() {}

  @override
  void disposePlayer() {}
}

void main() {
  group('resolveTvCornerStatusMode', () {
    test('covers all four combinations of topBarVisible and playerOverlayVisible', () {
      expect(
        resolveTvCornerStatusMode(topBarVisible: true, playerOverlayVisible: false),
        TvCornerStatusMode.full,
      );
      expect(
        resolveTvCornerStatusMode(topBarVisible: true, playerOverlayVisible: true),
        TvCornerStatusMode.full,
      );
      expect(
        resolveTvCornerStatusMode(topBarVisible: false, playerOverlayVisible: true),
        TvCornerStatusMode.compact,
      );
      expect(
        resolveTvCornerStatusMode(topBarVisible: false, playerOverlayVisible: false),
        TvCornerStatusMode.hidden,
      );
    });
  });

  group('PlayerOverlayNotifier', () {
    test('isolates multiple tokens, deduplicates identical entries, and separates controls vs modal', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(playerOverlayProvider.notifier);
      var notifications = 0;
      final sub = container.listen(
        playerOverlayProvider,
        (_, _) => notifications++,
      );
      addTearDown(sub.close);

      final tokenA = Object();
      final tokenB = Object();

      notifier.report(tokenA, ownerId: 'ugc:A', controlsVisible: true);
      expect(notifications, 1);
      expect(container.read(playerOverlayProvider).isControlsVisible, isTrue);
      expect(container.read(playerOverlayProvider).isModalVisible, isFalse);
      expect(container.read(playerOverlayProvider).hasAnyOverlay, isTrue);

      // Identical report is ignored
      notifier.report(tokenA, ownerId: 'ugc:A', controlsVisible: true);
      expect(notifications, 1);

      // Second token reports modal only
      notifier.report(
        tokenB,
        ownerId: 'ugc:B',
        controlsVisible: false,
        modalVisible: true,
      );
      expect(container.read(playerOverlayProvider).isControlsVisible, isTrue);
      expect(container.read(playerOverlayProvider).isModalVisible, isTrue);

      // Closing tokenA controls leaves modalVisible true but controlsVisible false
      notifier.report(tokenA, ownerId: 'ugc:A', controlsVisible: false);
      expect(container.read(playerOverlayProvider).isControlsVisible, isFalse);
      expect(container.read(playerOverlayProvider).isModalVisible, isTrue);
      expect(container.read(playerOverlayProvider).hasAnyOverlay, isTrue);

      // Unregister cleans up remaining token
      notifier.unregister(tokenB);
      expect(container.read(playerOverlayProvider).isModalVisible, isFalse);
      expect(container.read(playerOverlayProvider).hasAnyOverlay, isFalse);
    });
  });

  group('Standalone players sync TvStandalonePlayerStatusOverlay', () {
    testWidgets('TvPlayerScreen syncs hidden -> compact -> hidden (modal) -> compact -> hidden', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(StorageService(prefs)),
            authProvider.overrideWith(_StaticAuthNotifier.new),
            playerProvider('BVcorner1').overrideWith(() => _FakePlayerNotifier('BVcorner1')),
          ],
          child: MaterialApp(
            builder: TvFocusRoot.wrap(),
            home: const TvPlayerScreen(bvid: 'BVcorner1'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      TvShellStatusOverlay overlay() =>
          tester.widget<TvShellStatusOverlay>(find.byType(TvShellStatusOverlay));

      expect(overlay().interactive, isFalse);
      expect(overlay().mode, TvCornerStatusMode.hidden);

      // Menu key opens controls -> compact
      await tester.sendKeyDownEvent(LogicalKeyboardKey.contextMenu);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.contextMenu);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(overlay().mode, TvCornerStatusMode.compact);

      // Open right quality stack -> controls hidden -> status overlay hidden
      await tester.tap(find.text('1080P 高清'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(overlay().mode, TvCornerStatusMode.hidden);

      // Close right stack via back -> controls restored -> status overlay compact
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(overlay().mode, TvCornerStatusMode.compact);

      // Close controls via back -> status overlay hidden
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(overlay().mode, TvCornerStatusMode.hidden);
    });

    testWidgets('TvBangumiPlayerScreen (PGC) syncs corner status hidden <-> compact', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(StorageService(prefs)),
            authProvider.overrideWith(_StaticAuthNotifier.new),
            bangumiPlayerProvider(2001).overrideWith(() => _FakeBangumiNotifier(2001)),
          ],
          child: MaterialApp(
            builder: TvFocusRoot.wrap(),
            home: const TvBangumiPlayerScreen(seasonId: 2001),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      TvShellStatusOverlay overlay() =>
          tester.widget<TvShellStatusOverlay>(find.byType(TvShellStatusOverlay));

      expect(overlay().mode, TvCornerStatusMode.hidden);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.contextMenu);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.contextMenu);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(overlay().mode, TvCornerStatusMode.compact);

      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(overlay().mode, TvCornerStatusMode.hidden);
    });

    testWidgets('TvLivePlayerScreen syncs corner status hidden <-> compact', (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(StorageService(prefs)),
            authProvider.overrideWith(_StaticAuthNotifier.new),
            livePlayerProvider(77777).overrideWith(() => _FakeLiveNotifier(77777)),
          ],
          child: MaterialApp(
            builder: TvFocusRoot.wrap(),
            home: const TvLivePlayerScreen(roomId: 77777),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      TvShellStatusOverlay overlay() =>
          tester.widget<TvShellStatusOverlay>(find.byType(TvShellStatusOverlay));

      expect(overlay().mode, TvCornerStatusMode.hidden);

      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(overlay().mode, TvCornerStatusMode.compact);

      expect(TvBackDispatcher.instance.handleTopBack(), isTrue);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(overlay().mode, TvCornerStatusMode.hidden);
    });

    testWidgets(
      'route coverage isolates embedded player overlay and avoids duplicate FocusNode attachment',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final rootNavKey = GlobalKey<NavigatorState>();

        final router = GoRouter(
          navigatorKey: rootNavKey,
          initialLocation: RoutePaths.home,
          routes: [
            ShellRoute(
              builder: (context, state, child) => TvRouteFocusScope(
                stableKey: 'route.shell',
                child: TvMainShell(state: state, child: child),
              ),
              routes: [
                GoRoute(
                  path: RoutePaths.home,
                  builder: (context, state) => TvUgcPlayer(
                    renderVideoViewport: false,
                    autoLoadCompanion: false,
                    initialShowControls: true,
                    data: const TvUgcPlayerData(
                      bvid: 'BVembedded1',
                      title: '嵌入式播放器',
                      isPlaying: true,
                      duration: Duration(minutes: 5),
                    ),
                    actions: TvUgcPlayerActions(
                      onPlay: () {},
                      onPause: () {},
                      onSeekTo: (_) {},
                      onSeekBySeconds: (_) {},
                      onSelectQuality: (_) {},
                      onSelectSpeed: (_) {},
                      onSelectPlayMode: (_) {},
                      onSelectVideo: (_) {},
                    ),
                  ),
                ),
              ],
            ),
            GoRoute(
              path: RoutePaths.player,
              parentNavigatorKey: rootNavKey,
              builder: (context, state) {
                final bvid = state.pathParameters['bvid'] ?? '';
                return TvRouteFocusScope(
                  stableKey: 'route.player.$bvid',
                  child: TvPlayerScreen(bvid: bvid),
                );
              },
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              storageServiceProvider.overrideWithValue(StorageService(prefs)),
              authProvider.overrideWith(_StaticAuthNotifier.new),
              playerProvider('BVcorner1').overrideWith(() => _FakePlayerNotifier('BVcorner1')),
            ],
            child: MaterialApp.router(
              builder: TvFocusRoot.wrap(),
              routerConfig: router,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 260));

        // Shell embedded player has controls open -> shell status overlay is compact
        expect(
          tester.widget<TvShellStatusOverlay>(find.byType(TvShellStatusOverlay)).mode,
          TvCornerStatusMode.compact,
        );

        // Push standalone player route over shell
        router.push(RoutePaths.playerWithBvid('BVcorner1'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Covered embedded player stops reporting controlsVisible, so standalone starts hidden
        // and no duplicate FocusNode exception occurs.
        expect(tester.takeException(), isNull);
        final standaloneOverlay = tester.widget<TvShellStatusOverlay>(
          find.descendant(
            of: find.byType(TvStandalonePlayerStatusOverlay),
            matching: find.byType(TvShellStatusOverlay),
          ),
        );
        expect(standaloneOverlay.interactive, isFalse);
        expect(standaloneOverlay.mode, TvCornerStatusMode.hidden);

        // Pop back to shell -> embedded player becomes current again and restores compact overlay
        router.pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(TvPlayerScreen), findsNothing);
        expect(
          tester.widget<TvShellStatusOverlay>(
            find.descendant(
              of: find.byType(TvMainShell),
              matching: find.byType(TvShellStatusOverlay),
            ),
          ).mode,
          TvCornerStatusMode.compact,
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );
  });
}
