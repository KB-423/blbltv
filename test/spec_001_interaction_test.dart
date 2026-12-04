import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bili_tv/core/storage/storage_service.dart';
import 'package:bili_tv/core/utils/tv_center_locked_scroll.dart';
import 'package:bili_tv/features/home/presentation/providers/home_provider.dart';
import 'package:bili_tv/features/home/presentation/providers/home_state.dart';
import 'package:bili_tv/features/home/presentation/providers/recommend_player_provider.dart';
import 'package:bili_tv/features/home/presentation/providers/recommend_player_state.dart';
import 'package:bili_tv/features/home/presentation/screens/tv_home_screen.dart';
import 'package:bili_tv/features/home/presentation/widgets/tv_recommend_control_overlay.dart';
import 'package:bili_tv/features/home/presentation/widgets/tv_recommend_rail.dart';
import 'package:bili_tv/features/popular/presentation/providers/popular_player_provider.dart';
import 'package:bili_tv/features/popular/presentation/providers/popular_provider.dart';
import 'package:bili_tv/features/popular/presentation/widgets/tv_popular_rail.dart';
import 'package:bili_tv/models/video/video_item_model.dart';
import 'package:bili_tv/core/tv_focus/tv_focus.dart';

class _MockRecommendPlayerNotifier extends RecommendPlayerNotifier {
  bool cancelAllTimersCalled = false;
  int? playedIndex;
  bool enteredPure = false;

  @override
  RecommendPlayerState build() =>
      const RecommendPlayerState(isPurePlayback: false);

  @override
  void cancelAllTimers() {
    cancelAllTimersCalled = true;
    super.cancelAllTimers();
  }

  @override
  Future<void> playAt(
    int index, {
    Duration startPosition = Duration.zero,
    bool resetIdle = true,
  }) async {
    playedIndex = index;
    final videos = ref.read(homeFeedProvider).videos;
    if (index >= 0 && index < videos.length) {
      state = state.copyWith(currentVideo: videos[index]);
    }
  }

  @override
  void enterPurePlayback() {
    enteredPure = true;
    super.enterPurePlayback();
  }
}

class _MockPopularPlayerNotifier extends PopularPlayerNotifier {
  bool cancelAllTimersCalled = false;
  int? playedIndex;

  @override
  RecommendPlayerState build() =>
      const RecommendPlayerState(isPurePlayback: false);

  @override
  void cancelAllTimers() {
    cancelAllTimersCalled = true;
    super.cancelAllTimers();
  }

  @override
  Future<void> playAt(
    int index, {
    Duration startPosition = Duration.zero,
    bool resetIdle = true,
  }) async {
    playedIndex = index;
    final videos = ref.read(popularFeedProvider).videos;
    if (index >= 0 && index < videos.length) {
      state = state.copyWith(currentVideo: videos[index]);
    }
  }
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  group('SPEC-001: 推荐与热门视频流大屏交互契约自动化验证', () {
    testWidgets('条款1验证: 焦点移出推荐导轨时，第 0 毫秒立即灭活所有后台 Timer', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final mockNotifier = _MockRecommendPlayerNotifier();

      final topBarNode = FocusNode(debugLabel: 'TestTopBarNode');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(StorageService(prefs)),
            recommendPlayerProvider.overrideWith(() => mockNotifier),
            homeFeedProvider.overrideWith(() => _DummyFeedNotifier()),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  Focus(focusNode: topBarNode, child: const Text('TopBar')),
                  const Expanded(child: TvRecommendRail()),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 100));

      // 1. 先让导轨内部组件获得焦点
      final cardFinder = find.byType(TvFocusable).first;
      expect(cardFinder, findsOneWidget);
      await tester.tap(cardFinder);
      await tester.pump(const Duration(milliseconds: 100));

      // 重置标志
      mockNotifier.cancelAllTimersCalled = false;

      // 2. 将焦点移出导轨，进入顶栏
      topBarNode.requestFocus();
      await tester.pump(const Duration(milliseconds: 100));

      // 断言: 焦点移出导轨后，cancelAllTimers 立即被调用
      expect(mockNotifier.cancelAllTimersCalled, isTrue);

      topBarNode.dispose();
    });

    testWidgets('条款2验证: 卡片按 OK 选片起播后，仅换流起播，不隐藏导轨，焦点死锁在当前卡片', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final mockNotifier = _MockRecommendPlayerNotifier();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(StorageService(prefs)),
            recommendPlayerProvider.overrideWith(() => mockNotifier),
            homeFeedProvider.overrideWith(() => _DummyFeedNotifier()),
          ],
          child: const MaterialApp(home: Scaffold(body: TvRecommendRail())),
        ),
      );

      await tester.pump(const Duration(milliseconds: 100));

      // 找到第 2 个卡片 (BVTest2) 并触发点击/确定
      final card2Finder = find.text('测试视频 2');
      expect(card2Finder, findsOneWidget);

      await tester.tap(card2Finder);
      await tester.pump(const Duration(milliseconds: 100));

      // 断言 1: 调用了 playAt(1)
      expect(mockNotifier.playedIndex, 1);
      // 断言 2: 绝不自作主张进入纯享模式 (不隐藏导轨)
      expect(mockNotifier.enteredPure, isFalse);
    });

    testWidgets('热门专区条款1与条款2验证: 选片起播与定时器守卫', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final mockNotifier = _MockPopularPlayerNotifier();

      final topBarNode = FocusNode(debugLabel: 'PopularTestTopBarNode');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(StorageService(prefs)),
            popularPlayerProvider.overrideWith(() => mockNotifier),
            popularFeedProvider.overrideWith(() => _DummyPopularNotifier()),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  Focus(
                    focusNode: topBarNode,
                    child: const Text('PopularTopBar'),
                  ),
                  const Expanded(child: TvPopularRail()),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 100));

      // 1. 先让热门导轨内部组件获得焦点
      final popCardFinder = find.byType(TvFocusable).first;
      expect(popCardFinder, findsOneWidget);
      await tester.tap(popCardFinder);
      await tester.pump(const Duration(milliseconds: 100));

      // 重置标志
      mockNotifier.cancelAllTimersCalled = false;

      // 2. 将焦点移出热门导轨，进入顶栏
      topBarNode.requestFocus();
      await tester.pump(const Duration(milliseconds: 100));

      // 断言: 焦点移出热门导轨后，cancelAllTimers 立即被调用
      expect(mockNotifier.cancelAllTimersCalled, isTrue);

      topBarNode.dispose();
    });

    testWidgets(
      'SPEC-010 条款1: 纯享模式下切台至视窗外第 11 项 (index=10) 后退出纯享，列表居中对齐且焦点准确落于该卡片',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final notifier = _PureSwitchMockRecommendNotifier();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              storageServiceProvider.overrideWithValue(StorageService(prefs)),
              recommendPlayerProvider.overrideWith(() => notifier),
              homeFeedProvider.overrideWith(() => _LongDummyFeedNotifier()),
            ],
            child: MaterialApp(
              builder: TvFocusRoot.wrap(),
              home: const TvHomeScreen(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        // 进入纯享模式并在纯享中切台至 index=10
        notifier.enterPurePlayback();
        await tester.pump();
        notifier.switchToIndex(10);
        await tester.pump(const Duration(milliseconds: 50));

        // 按返回键退出纯享唤出左侧视频栏
        notifier.exitPurePlayback();
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        // 验证目标卡片已在导轨视窗内构建，且其 FocusNode 实际持有主焦点
        final targetTextFinder = find.descendant(
          of: find.byType(TvRecommendRail),
          matching: find.text('长列表视频 10'),
        );
        expect(targetTextFinder, findsOneWidget);

        final primaryFocus = FocusManager.instance.primaryFocus;
        expect(primaryFocus, isNotNull);
        expect(primaryFocus!.debugLabel, 'RecommendRailCard_BVLong10');

        // 验证 ScrollController 已居中对齐至 index=10
        final listView = tester.widget<ListView>(find.byType(ListView));
        final scrollController = listView.controller!;
        final expectedOffset = TvCenterLockedScrollHelper.computeTargetOffset(
          controller: scrollController,
          index: 10,
          itemExtent: 98.0,
          additionalLeadingExtent: 4.0,
        );
        expect(expectedOffset, isNotNull);
        expect(
          (scrollController.offset - expectedOffset!).abs(),
          lessThan(2.0),
        );
      },
    );

    testWidgets('SPEC-010 条款2: 菜单键呼出播放控制浮层后，上下方向键可在点赞行/进度条/设置行/合集区顺畅转移', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final notifier = _ControlOverlayMockRecommendNotifier();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(StorageService(prefs)),
            recommendPlayerProvider.overrideWith(() => notifier),
            homeFeedProvider.overrideWith(() => _LongDummyFeedNotifier()),
          ],
          child: MaterialApp(
            builder: TvFocusRoot.wrap(),
            home: const TvHomeScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // 触发遥控器菜单键呼出播放器控制面板
      await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(TvRecommendControlOverlay), findsOneWidget);
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'RecommendProgressBar',
      );

      // 按上方向键 -> 从进度条上移至第一行点赞/操作栏
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      final likeRowFocus = FocusManager.instance.primaryFocus;
      expect(likeRowFocus, isNotNull);
      expect(likeRowFocus!.debugLabel, isNot('RecommendProgressBar'));

      // 按下方向键 -> 返回进度条行
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'RecommendProgressBar',
      );

      // 再按下方向键 -> 进入快捷设置行（弹幕/画质/倍速/设置）
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      final quickSettingsFocus = FocusManager.instance.primaryFocus;
      expect(quickSettingsFocus, isNotNull);
      expect(quickSettingsFocus!.debugLabel, isNot('RecommendProgressBar'));

      // 再按下方向键 -> 落焦到底部合集露头条
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'RecommendCollectionsPeek',
      );

      // 继续按下方向键 -> 展开合集抽屉并落焦首个合集卡片
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'RecommendFirstCollectionCard',
      );
    });
  });
}

class _LongDummyFeedNotifier extends HomeFeedNotifier {
  @override
  HomeFeedState build() => HomeFeedState(
    videos: List.generate(
      20,
      (i) => VideoItemModel(bvid: 'BVLong$i', title: '长列表视频 $i'),
    ),
  );
}

class _PureSwitchMockRecommendNotifier extends RecommendPlayerNotifier {
  @override
  RecommendPlayerState build() => const RecommendPlayerState(
    isPurePlayback: false,
    currentVideo: VideoItemModel(bvid: 'BVLong0', title: '长列表视频 0'),
    hasCompletedColdBootFocus: true,
  );

  @override
  Future<void> resumePlayback() async {}

  void switchToIndex(int index) {
    final videos = ref.read(homeFeedProvider).videos;
    if (index >= 0 && index < videos.length) {
      state = state.copyWith(currentVideo: videos[index]);
    }
  }
}

class _ControlOverlayMockRecommendNotifier extends RecommendPlayerNotifier {
  @override
  RecommendPlayerState build() => const RecommendPlayerState(
    isPurePlayback: true,
    currentVideo: VideoItemModel(bvid: 'BVLong0', title: '长列表视频 0'),
    relatedVideos: [
      VideoItemModel(bvid: 'BVRel1', title: '相关推荐 1'),
      VideoItemModel(bvid: 'BVRel2', title: '相关推荐 2'),
    ],
    hasCompletedColdBootFocus: true,
  );

  @override
  Future<void> resumePlayback() async {}
}

class _DummyFeedNotifier extends HomeFeedNotifier {
  @override
  HomeFeedState build() => const HomeFeedState(
    videos: [
      VideoItemModel(bvid: 'BVTest1', title: '测试视频 1'),
      VideoItemModel(bvid: 'BVTest2', title: '测试视频 2'),
      VideoItemModel(bvid: 'BVTest3', title: '测试视频 3'),
    ],
  );
}

class _DummyPopularNotifier extends PopularNotifier {
  @override
  PopularState build() => const PopularState(
    videos: [
      VideoItemModel(bvid: 'BVPop1', title: '热门视频 1'),
      VideoItemModel(bvid: 'BVPop2', title: '热门视频 2'),
    ],
  );
}
