import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bili_tv/core/storage/storage_service.dart';
import 'package:bili_tv/core/utils/tv_center_locked_scroll.dart';
import 'package:bili_tv/features/home/presentation/providers/home_provider.dart';
import 'package:bili_tv/features/home/presentation/providers/home_state.dart';
import 'package:bili_tv/features/home/presentation/providers/recommend_player_provider.dart';
import 'package:bili_tv/features/home/presentation/providers/recommend_player_state.dart';
import 'package:bili_tv/features/home/presentation/screens/tv_home_screen.dart';
import 'package:bili_tv/features/home/presentation/widgets/tv_recommend_rail.dart';
import 'package:bili_tv/models/video/video_item_model.dart';
import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/core/tv_ui/tv_ui.dart';

class _FakeRecommendPlayerNotifier extends RecommendPlayerNotifier {
  int playedIndex = -1;
  int scheduledHoverIndex = -1;
  int resetIdleCount = 0;
  bool hoverCanceled = false;

  @override
  RecommendPlayerState build() {
    return const RecommendPlayerState(
      isLoading: false,
      isPurePlayback: false,
      showControls: false,
    );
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
  void scheduleHoverPlay(int index) {
    scheduledHoverIndex = index;
    hoverCanceled = false;
  }

  @override
  void cancelHoverPlay() {
    hoverCanceled = true;
  }

  @override
  void resetIdleTimer() {
    resetIdleCount++;
  }

  @override
  void enterPurePlayback() {
    state = state.copyWith(isPurePlayback: true);
  }

  @override
  void exitPurePlayback() {
    state = state.copyWith(isPurePlayback: false);
  }
}

class _TimedRecommendPlayerNotifier extends RecommendPlayerNotifier {
  _TimedRecommendPlayerNotifier({this.hasCompletedColdBootFocus = false});

  final bool hasCompletedColdBootFocus;
  Timer? _testIdleTimer;
  int resetIdleCount = 0;
  int cancelAllCount = 0;

  @override
  RecommendPlayerState build() {
    ref.onDispose(() {
      _testIdleTimer?.cancel();
    });
    return const RecommendPlayerState(
      isLoading: false,
      isPurePlayback: false,
      showControls: false,
    ).copyWith(hasCompletedColdBootFocus: hasCompletedColdBootFocus);
  }

  @override
  Future<void> resumePlayback() async {}

  @override
  void scheduleHoverPlay(int index) {}

  @override
  void resetIdleTimer() {
    resetIdleCount++;
    _testIdleTimer?.cancel();
    if (!state.isPurePlayback && !state.showControls) {
      _testIdleTimer = Timer(const Duration(seconds: 5), () {
        if (ref.mounted) {
          state = state.copyWith(isPurePlayback: true);
        }
      });
    }
  }

  @override
  void cancelAllTimers() {
    cancelAllCount++;
    _testIdleTimer?.cancel();
    _testIdleTimer = null;
  }
}

class _TestHomeFeedNotifier extends HomeFeedNotifier {
  int refreshCount = 0;
  int loadMoreCount = 0;

  @override
  HomeFeedState build() {
    return HomeFeedState(
      isLoading: false,
      videos: List.generate(
        8,
        (i) => VideoItemModel(
          id: i,
          bvid: 'BVtest$i',
          title: '测试视频 $i',
          owner: const VideoOwner(name: '测试UP'),
          stat: const VideoStat(view: 1000),
        ),
      ),
    );
  }

  @override
  Future<void> refresh() async {
    refreshCount++;
  }

  @override
  Future<void> loadMore() async {
    loadMoreCount++;
  }
}

class _WindowHomeFeedNotifier extends HomeFeedNotifier {
  @override
  HomeFeedState build() {
    return HomeFeedState(
      isLoading: false,
      videos: List.generate(
        100,
        (i) => VideoItemModel(
          id: i,
          bvid: 'BVwindow$i',
          title: '队列视频 $i',
          owner: const VideoOwner(name: '测试UP'),
        ),
      ),
    );
  }

  void trimHead(int count) {
    state = state.copyWith(videos: state.videos.sublist(count));
  }

  @override
  Future<void> loadMore() async {}
}

class _AutoPagingHomeFeedNotifier extends HomeFeedNotifier {
  var _nextId = 100;

  @override
  HomeFeedState build() {
    return HomeFeedState(
      isLoading: false,
      videos: List.generate(
        100,
        (i) => VideoItemModel(
          id: i,
          bvid: 'BVflow$i',
          title: '连续队列视频 $i',
          owner: const VideoOwner(name: '测试UP'),
        ),
      ),
    );
  }

  @override
  Future<void> loadMore() async {
    if (state.isLoadingMore) return;
    state = state.copyWith(isLoadingMore: true);
    await Future<void>.value();
    final additions = List.generate(12, (offset) {
      final id = _nextId + offset;
      return VideoItemModel(
        id: id,
        bvid: 'BVflow$id',
        title: '连续队列视频 $id',
        owner: const VideoOwner(name: '测试UP'),
      );
    });
    _nextId += additions.length;
    var combined = [...state.videos, ...additions];
    if (combined.length > HomeFeedNotifier.maxQueueSize) {
      combined = combined.sublist(
        combined.length - HomeFeedNotifier.retainedQueueSize,
      );
    }
    state = state.copyWith(videos: combined, isLoadingMore: false);
  }
}

void main() {
  testWidgets('first home card arms idle hide after cold-start focus', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final playerNotifier = _TimedRecommendPlayerNotifier();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(StorageService(prefs)),
          homeFeedProvider.overrideWith(_TestHomeFeedNotifier.new),
          recommendPlayerProvider.overrideWith(() => playerNotifier),
        ],
        child: MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: const TvHomeScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'RecommendRailCard_BVtest0',
    );
    expect(playerNotifier.resetIdleCount, greaterThan(0));

    await tester.pump(const Duration(seconds: 5, milliseconds: 200));
    expect(playerNotifier.state.isPurePlayback, isTrue);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('first home card arms idle hide after a previous home session', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final playerNotifier = _TimedRecommendPlayerNotifier(
      hasCompletedColdBootFocus: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(StorageService(prefs)),
          homeFeedProvider.overrideWith(_TestHomeFeedNotifier.new),
          recommendPlayerProvider.overrideWith(() => playerNotifier),
        ],
        child: MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: const TvHomeScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'RecommendRailCard_BVtest0',
    );
    expect(playerNotifier.resetIdleCount, greaterThan(0));

    await tester.pump(const Duration(seconds: 5, milliseconds: 200));
    expect(playerNotifier.state.isPurePlayback, isTrue);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('TvHomeScreen D-pad refresh and infinite scroll test', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storageService = StorageService(prefs);

    final notifier = _TestHomeFeedNotifier();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storageService),
          homeFeedProvider.overrideWith(() => notifier),
          recommendPlayerProvider.overrideWith(
            _FakeRecommendPlayerNotifier.new,
          ),
        ],
        child: MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: const TvHomeScreen(),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // 导轨无栏头与底色，直接呈现视频卡片。
    expect(find.text('推荐'), findsNothing);
    expect(find.textContaining('/8'), findsNothing);
    expect(find.text('测试视频 0'), findsWidgets);
    final railSurface = tester.widget<AnimatedContainer>(
      find.byKey(const ValueKey('home.recommend.rail.surface')),
    );
    expect(railSurface.decoration, isNull);

    // 点击推荐导轨中的视频卡片模拟遥控器确定键播放
    final railCard = find.descendant(
      of: find.byType(TvRecommendRail),
      matching: find.text('测试视频 0'),
    );
    await tester.tap(railCard);
    await tester.pump();

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets(
    'TvRecommendRail triggers loadMore when moving to the bottom cards',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);

      final feedNotifier = _TestHomeFeedNotifier();
      final playerNotifier = _FakeRecommendPlayerNotifier();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            homeFeedProvider.overrideWith(() => feedNotifier),
            recommendPlayerProvider.overrideWith(() => playerNotifier),
          ],
          child: MaterialApp(
            builder: TvFocusRoot.wrap(),
            home: const TvHomeScreen(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // 聚焦列表中的倒数项 (例如测试视频 6，总共有 8 项，index >= 8 - 4 会触发预加载)
      final card6 = find.descendant(
        of: find.byType(TvRecommendRail),
        matching: find.text('测试视频 6'),
      );
      expect(card6, findsOneWidget);
      await tester.tap(card6);
      await tester.pump();

      // 验证调用了 loadMore
      expect(feedNotifier.loadMoreCount, greaterThanOrEqualTo(1));
      // 验证触发了 playAt
      expect(playerNotifier.playedIndex, equals(6));

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
  );

  testWidgets('focused recommend card remains inside the rail viewport', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storageService = StorageService(prefs);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storageService),
          homeFeedProvider.overrideWith(_TestHomeFeedNotifier.new),
          recommendPlayerProvider.overrideWith(
            _FakeRecommendPlayerNotifier.new,
          ),
        ],
        child: MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: const TvHomeScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final surfaceFinder = find.byWidgetPredicate(
      (widget) =>
          widget is TvMaterialInteractiveSurface &&
          widget.stableKey == 'recommend.card.BVtest0',
    );
    final surface = tester.widget<TvMaterialInteractiveSurface>(surfaceFinder);
    expect(surface.focusNode, isNotNull);

    surface.focusNode!.requestFocus();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(surface.focusNode!.hasFocus, isTrue);

    final viewportRect = tester.getRect(
      find.descendant(
        of: find.byType(TvRecommendRail),
        matching: find.byType(ListView),
      ),
    );
    final scaleFinder = find
        .descendant(of: surfaceFinder, matching: find.byType(AnimatedScale))
        .first;
    expect(tester.widget<AnimatedScale>(scaleFinder).scale, greaterThan(1));
    final focusedCardRect = tester.getRect(
      find
          .descendant(
            of: surfaceFinder,
            matching: find.byType(AnimatedContainer),
          )
          .first,
    );

    expect(
      focusedCardRect.left,
      greaterThanOrEqualTo(viewportRect.left - 0.01),
    );
    expect(focusedCardRect.top, greaterThanOrEqualTo(viewportRect.top - 0.01));
    expect(focusedCardRect.right, lessThanOrEqualTo(viewportRect.right + 0.01));
    expect(
      focusedCardRect.bottom,
      lessThanOrEqualTo(viewportRect.bottom + 0.01),
    );

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('focus stays fixed while the rail scrolls and trims its head', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storageService = StorageService(prefs);
    final feedNotifier = _WindowHomeFeedNotifier();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storageService),
          homeFeedProvider.overrideWith(() => feedNotifier),
          recommendPlayerProvider.overrideWith(
            _FakeRecommendPlayerNotifier.new,
          ),
        ],
        child: MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: const TvHomeScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final railList = tester.widget<ListView>(
      find.descendant(
        of: find.byType(TvRecommendRail),
        matching: find.byType(ListView),
      ),
    );
    TvCenterLockedScrollHelper.scrollToFocusedItem(
      controller: railList.controller!,
      index: 50,
      itemExtent: 98.0,
      additionalLeadingExtent: 4.0,
      animate: false,
    );
    await tester.pump();

    Finder cardSurface(String bvid) => find.byWidgetPredicate(
      (widget) =>
          widget is TvMaterialInteractiveSurface &&
          widget.stableKey == 'recommend.card.$bvid',
    );
    Finder cardBox(Finder surfaceFinder) => find
        .descendant(of: surfaceFinder, matching: find.byType(AnimatedContainer))
        .first;

    final firstSurface = tester.widget<TvMaterialInteractiveSurface>(
      cardSurface('BVwindow50'),
    );
    firstSurface.focusNode!.requestFocus();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    final initialCenter = tester.getCenter(cardBox(cardSurface('BVwindow50')));

    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();

    // 换焦后的第一帧就必须完成槽位锁定，不能先让获焦环跳到下一项。
    final secondSurfaceOnFirstFrame = tester
        .widget<TvMaterialInteractiveSurface>(cardSurface('BVwindow51'));
    expect(secondSurfaceOnFirstFrame.focusNode!.hasFocus, isTrue);
    expect(
      tester.getCenter(cardBox(cardSurface('BVwindow51'))).dy,
      moreOrLessEquals(initialCenter.dy, epsilon: 2.0),
    );

    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();

    final secondSurface = tester.widget<TvMaterialInteractiveSurface>(
      cardSurface('BVwindow51'),
    );
    expect(secondSurface.focusNode!.hasFocus, isTrue);
    expect(
      tester.getCenter(cardBox(cardSurface('BVwindow51'))).dy,
      moreOrLessEquals(initialCenter.dy, epsilon: 2.0),
    );

    final focusedNode = secondSurface.focusNode!;
    final centerBeforeTrim = tester.getCenter(
      cardBox(cardSurface('BVwindow51')),
    );
    feedNotifier.trimHead(8);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    final retainedSurface = tester.widget<TvMaterialInteractiveSurface>(
      cardSurface('BVwindow51'),
    );
    expect(retainedSurface.focusNode, same(focusedNode));
    expect(focusedNode.hasFocus, isTrue);
    expect(
      tester.getCenter(cardBox(cardSurface('BVwindow51'))).dy,
      moreOrLessEquals(centerBeforeTrim.dy, epsilon: 2.0),
    );
    expect(feedNotifier.state.videos.first.bvid, 'BVwindow8');
    expect(find.text('队列视频 51'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('rapid downward navigation never escapes or skips rail cards', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storageService = StorageService(prefs);
    final feedNotifier = _WindowHomeFeedNotifier();
    final playerNotifier = _FakeRecommendPlayerNotifier();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storageService),
          homeFeedProvider.overrideWith(() => feedNotifier),
          recommendPlayerProvider.overrideWith(() => playerNotifier),
        ],
        child: MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: const TvHomeScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final railList = tester.widget<ListView>(
      find.descendant(
        of: find.byType(TvRecommendRail),
        matching: find.byType(ListView),
      ),
    );
    TvCenterLockedScrollHelper.scrollToFocusedItem(
      controller: railList.controller!,
      index: 50,
      itemExtent: 98.0,
      additionalLeadingExtent: 4.0,
      animate: false,
    );
    await tester.pump();

    final startSurface = tester.widget<TvMaterialInteractiveSurface>(
      find.byWidgetPredicate(
        (widget) =>
            widget is TvMaterialInteractiveSurface &&
            widget.stableKey == 'recommend.card.BVwindow50',
      ),
    );
    startSurface.focusNode!.requestFocus();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    for (var step = 1; step <= 30; step++) {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 16));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 16));

      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'RecommendRailCard_BVwindow${50 + step}',
        reason: 'step $step',
      );

      if (step == 10 || step == 20) {
        feedNotifier.trimHead(8);
        await tester.pump();
        await tester.pump();
      }
    }
    expect(playerNotifier.resetIdleCount, greaterThanOrEqualTo(30));

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets(
    'continuous bottom navigation keeps focus through paging and trim',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);
      final feedNotifier = _AutoPagingHomeFeedNotifier();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            homeFeedProvider.overrideWith(() => feedNotifier),
            recommendPlayerProvider.overrideWith(
              _FakeRecommendPlayerNotifier.new,
            ),
          ],
          child: MaterialApp(
            builder: TvFocusRoot.wrap(),
            home: const TvHomeScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final railList = tester.widget<ListView>(
        find.descendant(
          of: find.byType(TvRecommendRail),
          matching: find.byType(ListView),
        ),
      );
      TvCenterLockedScrollHelper.scrollToFocusedItem(
        controller: railList.controller!,
        index: 50,
        itemExtent: 98.0,
        additionalLeadingExtent: 4.0,
        animate: false,
      );
      await tester.pump();

      final startSurface = tester.widget<TvMaterialInteractiveSurface>(
        find.byWidgetPredicate(
          (widget) =>
              widget is TvMaterialInteractiveSurface &&
              widget.stableKey == 'recommend.card.BVflow50',
        ),
      );
      startSurface.focusNode!.requestFocus();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 320));

      for (var step = 1; step <= 80; step++) {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump(const Duration(milliseconds: 16));
        await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump(const Duration(milliseconds: 24));

        expect(
          FocusManager.instance.primaryFocus?.debugLabel,
          'RecommendRailCard_BVflow${50 + step}',
          reason:
              'step $step, range ${feedNotifier.state.videos.first.bvid}..'
              '${feedNotifier.state.videos.last.bvid}, '
              'loading=${feedNotifier.state.isLoadingMore}',
        );
        expect(
          FocusManager.instance.primaryFocus?.debugLabel,
          isNot(contains('CategoryBar')),
          reason: 'step $step escaped to the top bar',
        );
      }

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
  );

  test('VideoItemModel safely parses polymorphic rcmd_reason and stats', () {
    // 模拟真实 B 站 Map 结构的 rcmd_reason
    final jsonWithMapReason = {
      'id': 117533055126066,
      'bvid': 'BV1Ybxk6CEXy',
      'cid': 43195433550,
      'title': '测试推荐视频',
      'pic': 'http://i1.hdslb.com/bfs/archive/test.jpg',
      'duration': 831,
      'pubdate': 1793444400,
      'owner': {
        'mid': 730732,
        'name': '测试UP主',
        'face': 'http://i1.hdslb.com/bfs/face/test.jpg',
      },
      'stat': {'view': 936396, 'like': 39127, 'danmaku': 1691},
      'rcmd_reason': {'content': '百万播放', 'reason_type': 1},
    };

    final model1 = VideoItemModel.fromJson(jsonWithMapReason);
    expect(model1.bvid, 'BV1Ybxk6CEXy');
    expect(model1.id, 117533055126066);
    expect(model1.rcmdReason, '百万播放');
    expect(model1.owner?.name, '测试UP主');
    expect(model1.stat?.view, 936396);

    // 模拟字符串类型的 rcmd_reason
    final jsonWithStringReason = {
      'id': 100,
      'bvid': 'BV123',
      'rcmd_reason': '热门精选',
    };
    final model2 = VideoItemModel.fromJson(jsonWithStringReason);
    expect(model2.rcmdReason, '热门精选');

    // 模拟 null 类型的 rcmd_reason
    final jsonWithNullReason = {
      'id': 101,
      'bvid': 'BV456',
      'rcmd_reason': null,
    };
    final model3 = VideoItemModel.fromJson(jsonWithNullReason);
    expect(model3.rcmdReason, isNull);
  });

  test('VideoItemModel.fromSearchJson correctly parses search results and strips HTML', () {
    final searchJson = {
      'aid': 123456,
      'bvid': 'BV1kS8H6VERt',
      'title': '《<em class="keyword">黑神话</em>：悟空》演示',
      'pic': '//i0.hdslb.com/bfs/archive/pic.jpg',
      'author': '游戏科学',
      'mid': 99999,
      'upic': '//i0.hdslb.com/bfs/face/up.jpg',
      'play': 1234567,
      'video_review': 5432,
      'duration': '15:20',
      'pubdate': 1700000000,
    };

    final video = VideoItemModel.fromSearchJson(searchJson);
    expect(video.bvid, 'BV1kS8H6VERt');
    expect(video.title, '《黑神话：悟空》演示'); // 验证 HTML 标签清洗
    expect(video.pic, 'https://i0.hdslb.com/bfs/archive/pic.jpg'); // 验证协议头补齐
    expect(video.owner?.name, '游戏科学');
    expect(video.owner?.mid, 99999);
    expect(video.stat?.view, 1234567);
    expect(video.stat?.danmaku, 5432);
    expect(video.duration, 15 * 60 + 20); // 验证时间解析
  });
}
