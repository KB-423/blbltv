import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bili_tv/core/player/global_player_manager.dart';
import 'package:bili_tv/core/player/playback_session.dart';
import 'package:bili_tv/core/storage/storage_service.dart';
import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/features/home/presentation/providers/home_provider.dart';
import 'package:bili_tv/features/home/presentation/providers/home_state.dart';
import 'package:bili_tv/features/home/presentation/providers/recommend_player_provider.dart';
import 'package:bili_tv/features/home/presentation/widgets/tv_recommend_rail.dart';
import 'package:bili_tv/features/main/presentation/widgets/global_tv_video_surface.dart';
import 'package:bili_tv/features/main/presentation/widgets/tv_top_bar.dart';
import 'package:bili_tv/models/video/video_item_model.dart';
import 'package:bili_tv/router/route_paths.dart';
import 'package:bili_tv/widgets/tv_image.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.alexmercerind/media_kit_video'),
          (call) async {
            if (call.method == 'VideoOutputManager.Create') {
              return {
                'id': 0,
                'rect': {'top': 0, 'bottom': 0, 'left': 0, 'right': 0},
              };
            }
            return null;
          },
        );
  });

  group('SPEC-003: 冷启动首焦落卡片0、切页底图多租户隔离与断点自愈续播契约测试', () {
    testWidgets('推荐首卡与顶栏连续上下切焦不会发生延迟回弹', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final testVideos = [
        const VideoItemModel(bvid: 'BV_RACE_0', title: '连续焦点视频 0'),
        const VideoItemModel(bvid: 'BV_RACE_1', title: '连续焦点视频 1'),
      ];

      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(StorageService(prefs)),
          homeFeedProvider.overrideWith(
            () => _MockHomeFeedNotifier(HomeFeedState(videos: testVideos)),
          ),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            builder: TvFocusRoot.wrap(),
            home: const Scaffold(
              body: Column(
                children: [
                  TvCategoryBar(currentPath: RoutePaths.home),
                  Expanded(child: TvRecommendRail()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      TvFocusCoordinator.instance.focusTo(TvFocusId.navRecommend);
      await tester.pump();
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'CategoryBarRecommendTab',
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'RecommendRailCard_BV_RACE_0',
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'CategoryBarRecommendTab',
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'RecommendRailCard_BV_RACE_0',
      );

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      container.dispose();
    });

    testWidgets('条款1: 冷启动首屏数据就绪后，焦点自动锁定在推荐卡片0上，顶部分类栏无焦点', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final testVideos = [
        const VideoItemModel(bvid: 'BV001', title: '视频0'),
        const VideoItemModel(bvid: 'BV002', title: '视频1'),
      ];

      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(StorageService(prefs)),
          homeFeedProvider.overrideWith(
            () => _MockHomeFeedNotifier(HomeFeedState(videos: testVideos)),
          ),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: Column(
                children: const [
                  TvCategoryBar(currentPath: RoutePaths.home),
                  Expanded(child: TvRecommendRail()),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // 断言：焦点已自动落入 RecommendRailCard_0
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        contains('RecommendRailCard_BV001'),
      );

      final card0Finder = find.byKey(const ValueKey('BV001'));
      expect(card0Finder, findsOneWidget);

      final focusWidgets = tester.widgetList<Focus>(
        find.descendant(of: card0Finder, matching: find.byType(Focus)),
      );
      expect(focusWidgets.any((f) => f.focusNode?.hasFocus == true), isTrue);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(const SizedBox());
      container.dispose();
    });

    testWidgets('条款2: 视窗多租户隔离，预设 expectedOwner 为 recommend 时绝不渲染热门的封面图', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(StorageService(prefs)),
        ],
      );

      final manager = container.read(globalPlayerManagerProvider.notifier);

      // 1. 先将 recommend 存入缓存会话，封面为 recommend_cover.jpg
      const recSession = PlaybackSession(
        sessionId: 'recommend_BVRec',
        ownerId: 'recommend',
        videoUrl: '',
        coverUrl: 'https://img.com/recommend_cover.jpg',
      );
      await manager.claimPlayer(
        ownerId: 'recommend',
        session: recSession,
        autoPlay: false,
      );
      await manager.releasePlayer('recommend');

      // 2. 然后激活 popular 会话，封面为 popular_cover.jpg
      const popSession = PlaybackSession(
        sessionId: 'popular_BVPop',
        ownerId: 'popular',
        videoUrl: '',
        coverUrl: 'https://img.com/popular_cover.jpg',
      );
      await manager.claimPlayer(
        ownerId: 'popular',
        session: popSession,
        autoPlay: false,
      );

      // 此时全局 activeSession 为 popular，但视窗请求渲染 recommend
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: GlobalTvVideoSurface(expectedOwnerId: 'recommend'),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // 验证：绝对不展示 popular 的封面！
      final popImageFinder = find.byWidgetPredicate(
        (w) => w is TvImage && w.imageUrl.contains('popular_cover.jpg'),
      );
      expect(popImageFinder, findsNothing);

      // 验证：展示的是 recommend 的缓存封面
      final recImageFinder = find.byWidgetPredicate(
        (w) => w is TvImage && w.imageUrl.contains('recommend_cover.jpg'),
      );
      expect(recImageFinder, findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      container.dispose();
    });

    test('条款3: resumePlayback 能够精准从全局缓存提取断点进度与流并索取播放器控制权', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(StorageService(prefs)),
        ],
      );

      final globalManager = container.read(
        globalPlayerManagerProvider.notifier,
      );

      // 预置 recommend 缓存会话，设置断点为 00:25
      const testVideo = VideoItemModel(bvid: 'BVResume01', title: '断点恢复视频');
      final session = PlaybackSession(
        sessionId: 'recommend_BVResume01',
        ownerId: 'recommend',
        currentVideo: testVideo,
        videoUrl: '',
        coverUrl: 'https://img.com/rec.jpg',
        lastPosition: const Duration(seconds: 25),
      );

      await globalManager.claimPlayer(
        ownerId: 'recommend',
        session: session,
        autoPlay: false,
      );
      await globalManager.releasePlayer('recommend');

      // 验证 release 后缓存中包含了 25 秒的进度
      final cached = globalManager.getCachedSession('recommend');
      expect(cached, isNotNull);
      expect(cached?.lastPosition, const Duration(seconds: 25));

      // 调用 recommendPlayerProvider.resumePlayback()
      final recNotifier = container.read(recommendPlayerProvider.notifier);
      await recNotifier.resumePlayback();

      // 验证：成功索回所有权，activeOwnerId 恢复为 recommend
      expect(
        container.read(globalPlayerManagerProvider).activeOwnerId,
        'recommend',
      );

      container.dispose();
    });
  });
}

class _MockHomeFeedNotifier extends HomeFeedNotifier {
  final HomeFeedState _initial;
  _MockHomeFeedNotifier(this._initial);

  @override
  HomeFeedState build() => _initial;
}
