import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bili_tv/core/storage/storage_service.dart';
import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/features/home/presentation/providers/home_provider.dart';
import 'package:bili_tv/features/home/presentation/providers/home_state.dart';
import 'package:bili_tv/features/home/presentation/providers/recommend_player_provider.dart';
import 'package:bili_tv/features/home/presentation/providers/recommend_player_state.dart';
import 'package:bili_tv/features/home/presentation/screens/tv_home_screen.dart';
import 'package:bili_tv/features/main/presentation/screens/tv_main_shell.dart';
import 'package:bili_tv/features/player/presentation/ugc/tv_ugc_control_overlay.dart';
import 'package:bili_tv/features/player/presentation/ugc/tv_ugc_right_option_stack.dart';
import 'package:bili_tv/features/user/presentation/providers/auth_provider.dart';
import 'package:bili_tv/features/user/presentation/providers/auth_state.dart';
import 'package:bili_tv/models/video/play_url_model.dart';
import 'package:bili_tv/models/video/video_item_model.dart';
import 'package:bili_tv/router/route_paths.dart';

class _StaticAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(isCheckingLogin: false);
}

class _StaticHomeFeedNotifier extends HomeFeedNotifier {
  @override
  HomeFeedState build() {
    return const HomeFeedState(
      isLoading: false,
      videos: [
        VideoItemModel(id: 1, bvid: 'BVback1', title: '测试返回键视频 1'),
        VideoItemModel(id: 2, bvid: 'BVback2', title: '测试返回键视频 2'),
      ],
    );
  }

  @override
  Future<void> loadMore() async {}
}

class _FakeRecommendPlayerNotifier extends RecommendPlayerNotifier {
  @override
  RecommendPlayerState build() {
    return const RecommendPlayerState(
      isLoading: false,
      isPlaying: true,
      isPurePlayback: true,
      showControls: false,
      currentVideo: VideoItemModel(id: 1, bvid: 'BVback1', title: '测试返回键视频 1'),
      duration: Duration(minutes: 5),
      position: Duration(seconds: 40),
      currentQn: 80,
      qualities: [
        VideoQualityItem(qn: 80, desc: '1080P 高清'),
        VideoQualityItem(qn: 64, desc: '720P 高清'),
      ],
    );
  }

  @override
  Future<void> resumePlayback() async {}

  @override
  void pauseAndStopAudio() {}

  @override
  void resetIdleTimer() {}

  @override
  void cancelHoverPlay() {}

  @override
  void scheduleHoverPlay(int index) {}

  @override
  void togglePlay() {
    state = state.copyWith(isPlaying: !state.isPlaying);
  }

  @override
  void openControls() {
    state = state.copyWith(isPurePlayback: true, showControls: true);
  }

  @override
  void closeControls() {
    state = state.copyWith(showControls: false);
  }

  @override
  void exitPurePlayback() {
    state = state.copyWith(isPurePlayback: false, showControls: false);
  }

  @override
  void enterPurePlayback() {
    state = state.copyWith(isPurePlayback: true, showControls: false);
  }
}

Future<ProviderContainer> _pumpHomeInShell(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1280, 720);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);

  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      storageServiceProvider.overrideWithValue(StorageService(prefs)),
      authProvider.overrideWith(_StaticAuthNotifier.new),
      homeFeedProvider.overrideWith(_StaticHomeFeedNotifier.new),
      recommendPlayerProvider.overrideWith(_FakeRecommendPlayerNotifier.new),
    ],
  );
  addTearDown(container.dispose);

  final router = GoRouter(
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
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: TvHomeScreen()),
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
  await tester.pump(const Duration(milliseconds: 220));
  return container;
}

void main() {
  testWidgets(
    'Case A: closing controls via Back (and rapid second Back within fade-out) exits pure playback',
    (tester) async {
      final container = await _pumpHomeInShell(tester);

      // 打开控制浮层 -> showControls 必须为 true
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(find.byType(TvUgcControlOverlay), findsOneWidget);
      expect(container.read(recommendPlayerProvider).showControls, isTrue);

      // 第 1 次 Back 关闭控制浮层 -> showControls 必须立刻回到 false，保持纯享态（已隐藏不回弹）
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 30));
      expect(container.read(recommendPlayerProvider).showControls, isFalse);
      expect(container.read(recommendPlayerProvider).isPurePlayback, isTrue);

      // 在淡出动画窗口（160ms）内紧接着按第 2 次 Back -> 必须退出纯享恢复左侧视频栏
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(container.read(recommendPlayerProvider).isPurePlayback, isFalse);
      expect(container.read(recommendPlayerProvider).showControls, isFalse);
      expect(find.byType(TvUgcControlOverlay), findsNothing);
    },
  );

  testWidgets(
    'Case B: closing controls via OK on progress bar syncs showControls=false and next Back restores rail',
    (tester) async {
      final container = await _pumpHomeInShell(tester);

      // 播放态按 OK -> 暂停并弹出控制浮层（首焦落进度条）
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(container.read(recommendPlayerProvider).showControls, isTrue);
      expect(container.read(recommendPlayerProvider).isPlaying, isFalse);

      // 在进度条按 OK -> 收起浮层并恢复播放，但保持纯享态（视频栏不回弹）
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(container.read(recommendPlayerProvider).showControls, isFalse);
      expect(container.read(recommendPlayerProvider).isPurePlayback, isTrue);
      expect(container.read(recommendPlayerProvider).isPlaying, isTrue);

      // 主动按 Back -> 退出纯享恢复左侧视频栏
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(container.read(recommendPlayerProvider).isPurePlayback, isFalse);
    },
  );

  testWidgets(
    'Case C: 5s auto-hide closes controls cleanly so Back restores the video rail',
    (tester) async {
      final container = await _pumpHomeInShell(tester);

      // 菜单键呼出控制浮层（保持播放态以触发 5s 自动隐藏）
      await tester.sendKeyDownEvent(LogicalKeyboardKey.contextMenu);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.contextMenu);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(container.read(recommendPlayerProvider).showControls, isTrue);

      // 静止 5 秒自动隐藏
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 260));
      expect(container.read(recommendPlayerProvider).showControls, isFalse);
      expect(container.read(recommendPlayerProvider).isPurePlayback, isTrue);

      // 主动按 Back -> 退出纯享恢复左侧视频栏
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(container.read(recommendPlayerProvider).isPurePlayback, isFalse);
    },
  );

  testWidgets(
    'Case D: right quality sheet -> Back -> Back -> Back restores video rail',
    (tester) async {
      final container = await _pumpHomeInShell(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(find.text('1080P 高清'), findsOneWidget);

      TvFocusRuntime.current?.focusTargetByKey('ugc.fn.quality');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(find.byType(TvUgcRightOptionStack), findsOneWidget);

      // Back 1: 关闭右侧画质选项栈，回到控制浮层
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(find.byType(TvUgcRightOptionStack), findsNothing);
      expect(find.byType(TvUgcControlOverlay), findsOneWidget);
      expect(container.read(recommendPlayerProvider).showControls, isTrue);

      // Back 2: 关闭控制浮层，留在纯享态
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(container.read(recommendPlayerProvider).showControls, isFalse);
      expect(container.read(recommendPlayerProvider).isPurePlayback, isTrue);

      // Back 3: 退出纯享态，恢复左侧视频栏
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(container.read(recommendPlayerProvider).isPurePlayback, isFalse);
    },
  );
}
