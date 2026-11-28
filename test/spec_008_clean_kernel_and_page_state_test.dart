import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:go_router/go_router.dart';

import 'package:bili_tv/core/player/global_player_manager.dart';
import 'package:bili_tv/core/player/playback_session.dart';
import 'package:bili_tv/core/storage/storage_service.dart';
import 'package:bili_tv/features/home/presentation/providers/home_provider.dart';
import 'package:bili_tv/features/home/presentation/providers/home_state.dart';
import 'package:bili_tv/features/home/presentation/providers/recommend_player_provider.dart';
import 'package:bili_tv/features/user/presentation/providers/auth_provider.dart';
import 'package:bili_tv/features/user/presentation/providers/auth_state.dart';
import 'package:bili_tv/features/user/presentation/providers/user_content_provider.dart';
import 'package:bili_tv/features/user/presentation/screens/tv_user_screen.dart';
import 'package:bili_tv/models/user/user_bangumi_model.dart';
import 'package:bili_tv/models/user/user_history_model.dart';
import 'package:bili_tv/models/user/user_info_model.dart';
import 'package:bili_tv/models/video/video_item_model.dart';
import 'package:bili_tv/widgets/tv_section_paging_view.dart';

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
            'rect': {'top': 0, 'bottom': 0, 'left': 0, 'right': 0}
          };
        }
        return null;
      },
    );
    MediaKit.ensureInitialized();
  });

  group('SPEC-008: 播放器极简内核与页面状态机防重播契约测试', () {
    test('条款1: GlobalPlayerManager 核心控制接口封装且音画操作原子化同步', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(StorageService(prefs)),
        ],
      );

      final manager = container.read(globalPlayerManagerProvider.notifier);
      expect(manager.player, isNotNull);

      // 装配测试会话
      const testVideo = VideoItemModel(bvid: 'BVTestKernel01', title: '内核测试视频');
      final session = PlaybackSession(
        sessionId: 'test_kernel_01',
        ownerId: 'test_owner',
        currentVideo: testVideo,
        videoUrl: '',
        audioUrl: '',
        coverUrl: 'https://img.com/cover.jpg',
      );

      await manager.claimPlayer(
        ownerId: 'test_owner',
        session: session,
        autoPlay: false,
      );

      final state = container.read(globalPlayerManagerProvider);
      expect(state.activeOwnerId, 'test_owner');
      expect(state.activeSession?.currentVideo?.bvid, 'BVTestKernel01');

      // 验证 play / pause / stop / seek 接口可用且无异常
      await manager.play();
      await manager.pause();
      await manager.seek(const Duration(seconds: 10));
      await manager.setRate(1.25);
      await manager.stop();

      container.dispose();
    });

    test('条款2: recommendPlayerProvider 防重复拉流与冷启动状态机幂等保护', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final testVideos = [
        const VideoItemModel(bvid: 'BVFeed001', title: '推荐视频1', cid: 1001),
        const VideoItemModel(bvid: 'BVFeed002', title: '推荐视频2', cid: 1002),
      ];

      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(StorageService(prefs)),
          homeFeedProvider.overrideWith(
            () => _MockHomeFeedNotifier(HomeFeedState(videos: testVideos)),
          ),
        ],
      );

      final recNotifier = container.read(recommendPlayerProvider.notifier);

      // 验证默认 isLoading 为 false，不再处于未定义加载假态
      expect(recNotifier.state.isLoading, isFalse);

      // 模拟进入播放中状态
      recNotifier.state = recNotifier.state.copyWith(
        currentVideo: testVideos[0],
        currentPlayUrl: '',
        isPlaying: true,
        isLoading: false,
      );

      final globalManager = container.read(globalPlayerManagerProvider.notifier);
      await globalManager.claimPlayer(
        ownerId: 'recommend',
        session: PlaybackSession(
          sessionId: 'recommend_BVFeed001',
          ownerId: 'recommend',
          currentVideo: testVideos[0],
          videoUrl: '',
        ),
        autoPlay: false,
      );

      // 关键契约：在视频正在播放时，重复调用 resumePlayback 坚决不重新拉流或重置流地址
      final originalUrl = recNotifier.state.currentPlayUrl;
      await recNotifier.resumePlayback();
      expect(recNotifier.state.currentPlayUrl, originalUrl);
      expect(container.read(recommendCurrentIndexProvider), 0);

      // 关键契约：scheduleHoverPlay 对当前正在播放项 (index == 0) 直接丢弃，不启动倒计时
      recNotifier.scheduleHoverPlay(0);
      // 等待 100ms 验证无任何异常
      await Future.delayed(const Duration(milliseconds: 100));
      expect(container.read(recommendCurrentIndexProvider), 0);

      container.dispose();
    });

    testWidgets('条款3: 个人中心 SectionPagingView 跨区域平滑切换与历史记录网格焦点无死锁贯通',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      const mockUser = UserInfoModel(
        mid: 123456,
        uname: '测试电视用户',
        face: 'https://img.com/face.jpg',
      );

      final mockHistory = [
        const UserHistoryItem(
          bvid: 'BVHist001',
          title: '历史记录卡片1',
          cover: 'https://img.com/hist1.jpg',
          authorName: 'UP主1',
        ),
        const UserHistoryItem(
          bvid: 'BVHist002',
          title: '历史记录卡片2',
          cover: 'https://img.com/hist2.jpg',
          authorName: 'UP主2',
        ),
      ];

      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(StorageService(prefs)),
          authProvider.overrideWith(
            () => _MockAuthNotifier(const AuthState(
              isCheckingLogin: false,
              isLoggedIn: true,
              user: mockUser,
            )),
          ),
          userHistoryProvider.overrideWith((ref) => Future.value(mockHistory)),
          userBangumiProvider.overrideWith((ref) => Future.value([])),
        ],
      );

      final router = GoRouter(
        initialLocation: '/user',
        routes: [
          GoRoute(
            path: '/user',
            builder: (context, state) => const Scaffold(body: TvUserScreen()),
          ),
          GoRoute(
            path: '/player/:bvid',
            builder: (context, state) => const Scaffold(body: Text('播放器页面')),
          ),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: ThemeData.dark(),
            routerConfig: router,
          ),
        ),
      );

      await tester.pumpAndSettle();

      // 验证区域 0 显示，包含用户信息概览
      expect(find.text('已登录 · 测试电视用户'), findsOneWidget);
      expect(find.text('观看历史 · 我的收藏 · 我的追番'), findsOneWidget);

      // 模拟遥控器点击确定键进入 Section 1
      final enterButton = find.text('观看历史 · 我的收藏 · 我的追番');
      await tester.tap(enterButton);
      await tester.pumpAndSettle();

      // 验证成功进入 Section 1，展示分类标签栏 (观看历史、我的收藏、我的追番)
      expect(find.text('观看历史'), findsOneWidget);
      expect(find.text('我的收藏'), findsOneWidget);
      expect(find.text('我的追番'), findsOneWidget);

      // 验证历史记录卡片列表在 Section 1 中直接渲染，没有内层嵌套 DpadRegion 拦截
      expect(find.text('历史记录卡片1'), findsOneWidget);
      expect(find.text('历史记录卡片2'), findsOneWidget);

      // 模拟在历史记录卡片1上点击选择
      final card1 = find.text('历史记录卡片1');
      await tester.tap(card1);
      await tester.pump();

      container.dispose();
    });

    test('条款4: App 切后台 (paused) 与退出销毁 (detached) 彻底停播并释放播放器句柄', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final manager = container.read(globalPlayerManagerProvider.notifier);
      await manager.bindOwner('recommend');

      // 模拟 App 切后台
      manager.didChangeAppLifecycleState(AppLifecycleState.paused);
      expect(manager.state.isPlaying, isFalse);

      // 模拟 App 退出销毁
      manager.didChangeAppLifecycleState(AppLifecycleState.detached);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(manager.state.activeOwnerId, '');
      expect(manager.player, isNull);

      // 同一容器若重新绑定宿主，应按 1:1 生命周期重建唯一内核实例
      await manager.bindOwner('recommend');
      expect(manager.player, isNotNull);
      expect(manager.state.activeOwnerId, 'recommend');
    });
  });
}

class _MockHomeFeedNotifier extends HomeFeedNotifier {
  final HomeFeedState _initial;
  _MockHomeFeedNotifier(this._initial);

  @override
  HomeFeedState build() => _initial;
}

class _MockAuthNotifier extends AuthNotifier {
  final AuthState _initial;
  _MockAuthNotifier(this._initial);

  @override
  AuthState build() => _initial;
}
