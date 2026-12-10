import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bili_tv/core/network/api_client.dart';
import 'package:bili_tv/core/storage/storage_service.dart';
import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/core/tv_ui/tv_ui.dart';
import 'package:bili_tv/features/channel/data/models/channel_item_model.dart';
import 'package:bili_tv/features/channel/data/repositories/channel_repository.dart';
import 'package:bili_tv/features/channel/presentation/providers/channel_provider.dart';
import 'package:bili_tv/features/channel/presentation/screens/tv_channel_screen.dart';
import 'package:bili_tv/features/main/presentation/widgets/tv_top_bar.dart';
import 'package:bili_tv/features/popular/presentation/screens/tv_popular_screen.dart';
import 'package:bili_tv/features/popular/presentation/providers/popular_provider.dart';
import 'package:bili_tv/models/video/video_item_model.dart';

class _MockHttpAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;
  _MockHttpAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  setUpAll(() {});

  group('Channel Architecture & Repository Tests', () {
    test('Default channels contain standard primary and sub-channels', () {
      final channels = MainChannel.defaultChannels;
      expect(channels.isNotEmpty, isTrue);

      final gameChannel = channels.firstWhere((c) => c.name == '游戏');
      expect(gameChannel.rid, 4);
      expect(gameChannel.subChannels.any((s) => s.name == '单机游戏' && s.rid == 17), isTrue);
      expect(gameChannel.subChannels.any((s) => s.name == '电子竞技' && s.rid == 171), isTrue);

      final animeChannel = channels.firstWhere((c) => c.name == '动画');
      expect(animeChannel.rid, 1);
      expect(animeChannel.subChannels.any((s) => s.name == 'MAD·AMV' && s.rid == 24), isTrue);
    });

    test('ChannelRepository parses ranking/region API JSON into VideoItemModel', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = StorageService(prefs);
      final apiClient = ApiClient(storage);

      final mockData = {
        'code': 0,
        'message': 'OK',
        'data': [
          {
            'aid': '114296830825819',
            'bvid': 'BV1EvRUY1Edb',
            'typename': '单机游戏',
            'title': '“他是国王吗？”“不，他是传奇”',
            'play': 7843815,
            'review': 2159,
            'favorites': 136718,
            'coins': 9522,
            'mid': 333896150,
            'author': '擦擦玩游戏',
            'pic': 'http://i2.hdslb.com/bfs/archive/test.jpg',
            'duration': '1:16',
          },
          {
            'aid': '999888',
            'bvid': 'BV1xx411c7mD',
            'typename': '单机游戏',
            'title': '测试长视频',
            'play': 12000,
            'review': 50,
            'favorites': 800,
            'coins': 300,
            'mid': 12345,
            'author': '测试UP',
            'pic': 'http://i2.hdslb.com/test2.jpg',
            'duration': '1:02:15',
          },
        ],
      };

      apiClient.dio.httpClientAdapter = _MockHttpAdapter((options) async {
        return ResponseBody.fromString(
          jsonEncode(mockData),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      final repository = ChannelRepository(apiClient);
      final videos = await repository.fetchChannelVideos(rid: 17);

      expect(videos.length, 2);
      expect(videos[0].bvid, 'BV1EvRUY1Edb');
      expect(videos[0].title, '“他是国王吗？”“不，他是传奇”');
      expect(videos[0].owner?.name, '擦擦玩游戏');
      expect(videos[0].stat?.view, 7843815);
      expect(videos[0].duration, 76); // 1:16 -> 76 seconds
      expect(videos[0].rcmdReason, '单机游戏');

      expect(videos[1].duration, 3735); // 1:02:15 -> 3600 + 120 + 15 = 3735 seconds
    });

    test('ChannelRepository routes cate/search, newlist fallback, and composite channel aggregation consistently', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = StorageService(prefs);
      final apiClient = ApiClient(storage);

      apiClient.dio.httpClientAdapter = _MockHttpAdapter((options) async {
        final path = options.path;
        if (path.contains('cate/search')) {
          final cateId = options.queryParameters['cate_id'];
          // 模拟一级主频道(4)与合集主频道(223)在 cate/search 返回空，其余子频道返回完整 20 条
          if (cateId == 4 || cateId == 223) {
            return ResponseBody.fromString(
              jsonEncode({'code': 0, 'result': []}),
              200,
              headers: {
                Headers.contentTypeHeader: [Headers.jsonContentType],
              },
            );
          }
          return ResponseBody.fromString(
            jsonEncode({
              'code': 0,
              'result': List.generate(
                20,
                (i) => {
                  'id': 1000 + i,
                  'bvid': 'BV_CATE_${cateId}_$i',
                  'title': '子频道 $cateId 视频 $i',
                  'pic': '//i0.hdslb.com/bfs/archive/sub_$i.jpg',
                  'duration': 185,
                  'author': 'UP_$i',
                  'mid': 100 + i,
                  'play': '1076280',
                  'favorites': 300,
                  'review': 12,
                },
              ),
            }),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }

        if (path.contains('newlist')) {
          final rid = options.queryParameters['rid'];
          if (rid == 4) {
            return ResponseBody.fromString(
              jsonEncode({
                'code': 0,
                'data': {
                  'archives': List.generate(
                    20,
                    (i) => {
                      'aid': 2000 + i,
                      'bvid': 'BV_MAIN_${rid}_$i',
                      'title': '主频道 $rid 视频 $i',
                      'pic': 'https://i0.hdslb.com/main_$i.jpg',
                      'duration': 240,
                      'owner': {'mid': 200 + i, 'name': 'MainUP_$i', 'face': ''},
                      'stat': {'view': 99000, 'favorite': 500, 'coin': 50, 'reply': 20},
                    },
                  ),
                },
              }),
              200,
              headers: {
                Headers.contentTypeHeader: [Headers.jsonContentType],
              },
            );
          }
          return ResponseBody.fromString(
            jsonEncode({
              'code': 0,
              'data': {'archives': []},
            }),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }

        return ResponseBody.fromString(
          jsonEncode({'code': 0, 'data': []}),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      final repository = ChannelRepository(apiClient);

      // 1. 细分频道 (rid=230) 走 cate/search 返回完整 20 条，且 // 封面补全 https:、字符串 play 正常解析
      final subVideos = await repository.fetchChannelVideos(rid: 230, pn: 1);
      expect(subVideos.length, 20);
      expect(subVideos.first.pic, 'https://i0.hdslb.com/bfs/archive/sub_0.jpg');
      expect(subVideos.first.stat?.view, 1076280);

      // 2. 一级主频道 (rid=4) 自动回落 newlist 返回完整 20 条
      final mainVideos = await repository.fetchChannelVideos(rid: 4, pn: 1);
      expect(mainVideos.length, 20);
      expect(mainVideos.first.bvid, 'BV_MAIN_4_0');

      // 3. 合集频道 (rid=223 汽车) 自动聚合子频道返回完整 20 条
      final compositeVideos = await repository.fetchChannelVideos(rid: 223, pn: 1);
      expect(compositeVideos.length, 20);
    });
  });

  group('ChannelProvider State Machine Tests', () {
    test('ChannelNotifier updates main and sub channels properly', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = StorageService(prefs);
      final apiClient = ApiClient(storage);

      apiClient.dio.httpClientAdapter = _MockHttpAdapter((options) async {
        final rid = options.queryParameters['rid'] ?? options.queryParameters['cate_id'];
        return ResponseBody.fromString(
          jsonEncode({
            'code': 0,
            'data': [
              {
                'bvid': 'BV_TEST_$rid',
                'title': 'Test Video for rid $rid',
                'play': 500,
                'author': 'UP',
                'pic': '',
                'duration': '2:30',
              },
            ],
          }),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      final container = ProviderContainer(
        overrides: [channelRepositoryProvider.overrideWithValue(ChannelRepository(apiClient))],
      );

      addTearDown(container.dispose);

      // Initial state
      final initial = container.read(channelProvider);
      expect(initial.selectedMainIndex, 0);
      expect(initial.selectedSubIndex, 0);
      expect(initial.currentMainChannel.name, '游戏');

      // Wait for initial fetch
      await container.pump();
      await Future.delayed(const Duration(milliseconds: 50));
      final loadedInitial = container.read(channelProvider);
      expect(loadedInitial.videos.hasValue, isTrue);
      expect(loadedInitial.videos.value!.first.bvid, 'BV_TEST_4');

      // Switch to sub-channel index 1 (单机游戏, rid: 17)
      await container.read(channelProvider.notifier).selectSubChannel(1);
      final subState = container.read(channelProvider);
      expect(subState.selectedSubIndex, 1);
      expect(subState.currentSubChannel.name, '单机游戏');
      expect(subState.videos.value!.first.bvid, 'BV_TEST_17');

      // Switch to main channel index 1 (动画, rid: 1)
      await container.read(channelProvider.notifier).selectMainChannel(1);
      final mainState = container.read(channelProvider);
      expect(mainState.selectedMainIndex, 1);
      expect(mainState.selectedSubIndex, 0);
      expect(mainState.currentMainChannel.name, '动画');
      expect(mainState.videos.value!.first.bvid, 'BV_TEST_1');
    });
  });

  group('TvChannelScreen Widget Rendering Tests', () {
    testWidgets('left primary channel Up moves to previous item before top nav', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            channelProvider.overrideWith(
              () => _MockChannelNotifier(const [
                VideoItemModel(bvid: 'BV_CHANNEL_UP_0', title: '频道上移测试视频'),
              ]),
            ),
          ],
          child: MaterialApp(
            builder: TvFocusRoot.wrap(),
            home: const Scaffold(body: TvChannelScreen()),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // 显式进入二级细分频道首项（页面挂载不自动抢焦）
      TvFocusRuntime.current?.focusGroupByKey('channel.sub.list');
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'ChannelMainCategory_0');

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'ChannelMainCategory_1');

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'ChannelMainCategory_0');
    });

    testWidgets('channel returns to the remembered video card after top nav', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final videos = List.generate(
        20,
        (index) => VideoItemModel(
          bvid: 'BV_CHANNEL_MEMORY_$index',
          title: '频道记忆卡片 $index',
          pic: 'https://example.com/channel-$index.jpg',
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [channelProvider.overrideWith(() => _MockChannelNotifier(videos))],
          child: MaterialApp(
            builder: TvFocusRoot.wrap(),
            home: Scaffold(
              body: Column(
                children: const [
                  TvCategoryBar(currentPath: '/channel'),
                  Expanded(child: TvChannelScreen()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // 从顶栏按 Down 进入频道内容区，再向右进入右侧网格
      TvFocusCoordinator.instance.focusTo(TvFocusId.navChannel);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'ChannelVideoCard_1');

      // 向下滚动两行到第 3 行第 0 列 (index 8)，再向左回到左侧细分频道，再向右必须精准落回 index 8（既不卡死也不跳回第 0 卡）
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 220));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 220));
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'ChannelVideoCard_8');

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'ChannelSubCategory_0');

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump(const Duration(milliseconds: 220));
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'ChannelVideoCard_8');

      // 回到第 1 行测试顶栏 Up -> Down 记忆
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump(const Duration(milliseconds: 220));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump(const Duration(milliseconds: 220));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'ChannelVideoCard_1');

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'CategoryBarChannelTab');

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'ChannelVideoCard_1');
    });

    testWidgets('TvChannelScreen renders left sub-channels and right video card grid', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final mockVideos = [
        const VideoItemModel(
          bvid: 'BV_TEST_CARD_1',
          title: '精选视频 1',
          pic: 'https://example.com/pic1.jpg',
          duration: 180,
          owner: VideoOwner(name: '测试UP 1'),
          stat: VideoStat(view: 10000),
          rcmdReason: '单机游戏',
        ),
        const VideoItemModel(
          bvid: 'BV_TEST_CARD_2',
          title: '精选视频 2',
          pic: 'https://example.com/pic2.jpg',
          duration: 300,
          owner: VideoOwner(name: '测试UP 2'),
          stat: VideoStat(view: 25000),
          rcmdReason: '单机游戏',
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            channelProvider.overrideWith(() {
              return _MockChannelNotifier(mockVideos);
            }),
          ],
          child: const MaterialApp(home: TvChannelScreen()),
        ),
      );

      await tester.pumpAndSettle();

      // Check left channels panel
      expect(find.text('游戏'), findsWidgets);
      expect(find.text('动画'), findsWidgets);
      expect(find.text('科技'), findsWidgets);
      expect(find.text('全部游戏'), findsWidgets);
      expect(find.text('单机游戏'), findsWidgets);

      // Check right selection cards
      expect(find.text('精选视频 1'), findsOneWidget);
      expect(find.text('精选视频 2'), findsOneWidget);
    });
  });

  group('TvPopularScreen Video Stream Widget Tests', () {
    testWidgets('TvPopularScreen renders stream rail with medals and video badges', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final mockPopularVideos = [
        const VideoItemModel(
          bvid: 'BV_POP_1',
          title: '全站热门第一名',
          pic: 'https://example.com/p1.jpg',
          duration: 240,
          owner: VideoOwner(name: '百大UP主'),
          stat: VideoStat(view: 5000000),
        ),
        const VideoItemModel(
          bvid: 'BV_POP_2',
          title: '全站热门第二名',
          pic: 'https://example.com/p2.jpg',
          duration: 150,
          owner: VideoOwner(name: '热门UP主'),
          stat: VideoStat(view: 3200000),
        ),
      ];

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = StorageService(prefs);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            popularFeedProvider.overrideWith(() {
              return _MockPopularNotifier(mockPopularVideos);
            }),
          ],
          child: const MaterialApp(home: TvPopularScreen()),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      // The transparent rail starts directly with video cards and has no header.
      expect(find.text('热门'), findsNothing);
      expect(find.text('全站热门第一名'), findsWidgets);
      expect(find.text('全站热门第二名'), findsOneWidget);
      expect(find.text('TOP 1'), findsWidgets);
      expect(find.text('TOP 2'), findsOneWidget);
      final railSurface = tester.widget<AnimatedContainer>(
        find.byKey(const ValueKey('popular.rail.surface')),
      );
      expect(railSurface.decoration, isNull);

      final cardSurfaceFinder = find.byWidgetPredicate(
        (widget) =>
            widget is TvMaterialInteractiveSurface && widget.stableKey == 'popular.card.BV_POP_1',
      );
      final cardSurface = tester.widget<TvMaterialInteractiveSurface>(cardSurfaceFinder);
      expect(cardSurface.focusNode, isNotNull);

      cardSurface.focusNode!.requestFocus();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 320));

      final viewportRect = tester.getRect(
        find.descendant(of: find.byType(TvPopularScreen), matching: find.byType(ListView)),
      );
      final focusedCardRect = tester.getRect(
        find.descendant(of: cardSurfaceFinder, matching: find.byType(AnimatedContainer)).first,
      );
      expect(focusedCardRect.left, greaterThanOrEqualTo(viewportRect.left - 0.01));
      expect(focusedCardRect.top, greaterThanOrEqualTo(viewportRect.top - 0.01));
      expect(focusedCardRect.right, lessThanOrEqualTo(viewportRect.right + 0.01));
      expect(focusedCardRect.bottom, lessThanOrEqualTo(viewportRect.bottom + 0.01));
    });
  });
}

class _MockChannelNotifier extends ChannelNotifier {
  final List<VideoItemModel> _preset;
  _MockChannelNotifier(this._preset);

  @override
  ChannelState build() {
    return ChannelState(
      selectedMainIndex: 0,
      selectedSubIndex: 0,
      videos: AsyncValue.data(_preset),
    );
  }

  @override
  Future<void> selectSubChannel(int subIndex) async {}

  @override
  Future<void> selectMainChannel(int mainIndex) async {}
}

class _MockPopularNotifier extends PopularNotifier {
  final List<VideoItemModel> _preset;
  _MockPopularNotifier(this._preset);

  @override
  PopularState build() {
    return PopularState(videos: _preset, isLoading: false);
  }
}
