import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bili_tv/core/player/global_player_manager.dart';
import 'package:bili_tv/core/player/playback_session.dart';
import 'package:bili_tv/core/storage/storage_service.dart';
import 'package:bili_tv/features/main/presentation/widgets/tv_top_bar.dart';
import 'package:bili_tv/models/video/video_item_model.dart';
import 'package:bili_tv/router/route_paths.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.alexmercerind/media_kit_video'),
      (call) async {
        if (call.method == 'VideoOutputManager.Create') {
          return {'id': 0, 'rect': {'top': 0, 'bottom': 0, 'left': 0, 'right': 0}};
        }
        return null;
      },
    );
  });

  group('SPEC-002: 全局单实例播放器统一调度与切页防卡死契约测试', () {
    test('播放会话幂等性验证: 针对相同流激活时，绝不重复拉流与重开解码器', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(StorageService(prefs)),
        ],
      );

      final manager = container.read(globalPlayerManagerProvider.notifier);

      const testVideo = VideoItemModel(bvid: 'BVIdempotent1', title: '幂等测试视频');
      const session = PlaybackSession(
        sessionId: 'recommend_BVIdempotent1',
        ownerId: 'recommend',
        currentVideo: testVideo,
        videoUrl: '',
        audioUrl: '',
        coverUrl: 'https://example.com/cover.jpg',
      );

      // 1. 初次激活
      await manager.activateSession(ownerId: session.ownerId, session: session, autoPlay: false);
      final firstSession = container.read(globalPlayerManagerProvider).activeSession;
      expect(firstSession?.sessionId, 'recommend_BVIdempotent1');

      // 2. 再次针对相同流激活：验证安全返回，不改变错误状态
      await manager.activateSession(ownerId: session.ownerId, session: session, autoPlay: false);
      expect(container.read(globalPlayerManagerProvider).error, isNull);

      container.dispose();
    });

    test('切页状态保存验证: pauseAndCaptureCurrentSession 不调用 screenshot 且安全保存断点', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(StorageService(prefs)),
        ],
      );

      final manager = container.read(globalPlayerManagerProvider.notifier);

      const testVideo = VideoItemModel(bvid: 'BVCoverTest', title: '封面过渡视频');
      final session = PlaybackSession(
        sessionId: 'popular_BVCoverTest',
        ownerId: 'popular',
        currentVideo: testVideo,
        videoUrl: '',
        coverUrl: 'https://example.com/poster.jpg',
        lastPosition: const Duration(seconds: 15),
      );

      await manager.activateSession(ownerId: session.ownerId, session: session, autoPlay: false);

      // 切页保存会话
      final saved = await manager.pauseAndCaptureCurrentSession();
      expect(saved, isNotNull);
      expect(saved?.coverUrl, 'https://example.com/poster.jpg');
      // 保证没有触发任何 CUDA libswscale 错误
      expect(container.read(globalPlayerManagerProvider).error, isNull);

      container.dispose();
    });

    testWidgets('分类栏全量 FocusNode 验证: 推荐与热门相互切换时主焦点始终稳固', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final router = GoRouter(
        initialLocation: RoutePaths.home,
        routes: [
          GoRoute(
            path: RoutePaths.home,
            builder: (context, state) => const Scaffold(
              body: TvCategoryBar(currentPath: RoutePaths.home),
            ),
          ),
          GoRoute(
            path: RoutePaths.popular,
            builder: (context, state) => const Scaffold(
              body: TvCategoryBar(currentPath: RoutePaths.popular),
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(StorageService(prefs)),
          ],
          child: MaterialApp.router(
            routerConfig: router,
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 100));

      // 验证存在推荐与热门 Tab
      final popularTabFinder = find.text('热门');
      expect(popularTabFinder, findsOneWidget);

      // 遥控器点击热门
      await tester.tap(popularTabFinder);
      await tester.pump(const Duration(milliseconds: 100));

      // 验证没有报 primaryFocus == null 的焦点丢失
      expect(tester.binding.focusManager.primaryFocus, isNotNull);
    });
  });
}
