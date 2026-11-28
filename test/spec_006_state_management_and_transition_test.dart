import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bili_tv/core/player/global_player_manager.dart';
import 'package:bili_tv/core/storage/storage_service.dart';
import 'package:bili_tv/features/home/presentation/providers/home_provider.dart';
import 'package:bili_tv/features/home/presentation/providers/home_state.dart';
import 'package:bili_tv/features/home/presentation/providers/recommend_player_provider.dart';
import 'package:bili_tv/features/home/presentation/widgets/tv_recommend_rail.dart';
import 'package:bili_tv/features/main/presentation/providers/nav_rail_focus_provider.dart';
import 'package:bili_tv/features/main/presentation/providers/shell_background_provider.dart';
import 'package:bili_tv/features/main/presentation/widgets/tv_top_bar.dart';
import 'package:bili_tv/models/video/video_item_model.dart';
import 'package:bili_tv/router/route_paths.dart';

class _MockHomeFeedNotifier extends HomeFeedNotifier {
  final HomeFeedState _initialState;
  _MockHomeFeedNotifier(this._initialState);

  @override
  HomeFeedState build() => _initialState;
}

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
    MediaKit.ensureInitialized();
  });

  group('SPEC-006: 状态管理严密闭环与换台平滑衔接契约测试', () {
    testWidgets('条款1: 冷启动首焦落卡片0后标记完成，后续不再重置首焦，切回列表精准定位当前播放项', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final testVideos = [
        const VideoItemModel(bvid: 'BV001', title: '视频0'),
        const VideoItemModel(bvid: 'BV002', title: '视频1'),
        const VideoItemModel(bvid: 'BV003', title: '视频2'),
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
          child: const MaterialApp(
            home: Scaffold(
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

      // 验证冷启动后 Card 0 获得焦点
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        contains('RecommendRailCard_0'),
      );
      expect(
        container.read(recommendPlayerProvider).hasCompletedColdBootFocus,
        isTrue,
      );

      // 模拟换台到第 2 项（视频1）
      container.read(recommendPlayerProvider.notifier).playAt(1);
      await tester.pump();

      // 模拟进入纯享模式然后退出纯享模式
      container.read(recommendPlayerProvider.notifier).enterPurePlayback();
      await tester.pump();
      container.read(recommendPlayerProvider.notifier).exitPurePlayback();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // 验证退出纯享模式后，焦点精准回到 RecommendRailCard_1，绝不回跳到 Card 0！
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        contains('RecommendRailCard_1'),
      );

      await tester.pumpWidget(const SizedBox());
      container.dispose();
    });

    testWidgets('条款2: 分类栏持久化 FocusNode 贯穿折叠全生命周期，按向下键精准交接回内容区', (tester) async {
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
          child: const MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  TvTopBar(currentPath: RoutePaths.home),
                  Expanded(child: TvRecommendRail()),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final navService = container.read(navRailFocusServiceProvider);
      // 验证持久化 recommendFocusNode 可以请求焦点
      expect(navService.recommendFocusNode.canRequestFocus, isTrue);

      // 将焦点移入顶部分类栏推荐 Tab
      navService.focusSelected(RoutePaths.home);
      await tester.pump();
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        contains('CategoryBarRecommendTab'),
      );

      // 按下遥控器向下键
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // 验证焦点已顺畅交接回当前内容卡片 RecommendRailCard_0
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        contains('RecommendRailCard_0'),
      );

      await tester.pumpWidget(const SizedBox());
      container.dispose();
    });

    testWidgets('条款3: 换台第 0 毫秒展示目标视频封面预览图，消除黑屏与停顿', (tester) async {
      final container = ProviderContainer();
      final manager = container.read(globalPlayerManagerProvider.notifier);

      manager.prepareForSwitch(
        ownerId: 'recommend',
        coverUrl: 'https://i0.hdslb.com/bfs/archive/test_cover.jpg',
      );

      final kernelState = container.read(globalPlayerManagerProvider);
      expect(kernelState.pendingCoverUrl, 'https://i0.hdslb.com/bfs/archive/test_cover.jpg');
      expect(kernelState.isFirstFrameRendered, isFalse);

      container.dispose();
    });
  });
}
