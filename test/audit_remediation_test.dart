import 'package:bili_tv/core/network/api_client.dart';
import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/features/live/data/repositories/live_repository.dart';
import 'package:bili_tv/features/player/data/repositories/player_repository.dart';
import 'package:bili_tv/features/player/presentation/live/tv_live_player.dart';
import 'package:bili_tv/features/player/presentation/ugc/tv_playback_queue.dart';
import 'package:bili_tv/features/player/presentation/ugc/tv_ugc_player.dart';
import 'package:bili_tv/features/player/presentation/ugc/tv_ugc_player_contract.dart';
import 'package:bili_tv/features/player/presentation/ugc/ugc_video_companion_provider.dart';
import 'package:bili_tv/models/video/video_collection_model.dart';
import 'package:bili_tv/models/video/video_item_model.dart';
import 'package:bili_tv/models/video/video_part_model.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeFailingCompanionRepo extends Fake implements PlayerRepository {
  bool favResult = false;
  bool tripleResult = false;
  int toggleFavoriteCalls = 0;

  @override
  Future<
    ({
      String title,
      int cid,
      int aid,
      int durationSeconds,
      String desc,
      VideoOwner? owner,
      VideoStat? stat,
      VideoCollectionModel? ugcSeason,
      List<VideoPartItem> pages,
    })
  >
  fetchFullVideoDetail(String bvid) async {
    return (
      title: '测试视频',
      cid: 100,
      aid: 9527,
      durationSeconds: 120,
      desc: '简介',
      owner: null,
      stat: null,
      ugcSeason: null,
      pages: const <VideoPartItem>[],
    );
  }

  @override
  Future<List<VideoItemModel>> fetchRelatedVideos(String bvid) async => const [];

  @override
  Future<bool> fetchHasLike(String bvid) async => false;

  @override
  Future<bool> fetchHasCoin(String bvid) async => false;

  @override
  Future<bool> fetchHasFav(int aid) async => false;

  @override
  Future<bool> toggleFavorite({
    required int aid,
    required bool currentFav,
  }) async {
    toggleFavoriteCalls++;
    return favResult;
  }

  @override
  Future<bool> doTriple(String bvid) async => tripleResult;
}

void main() {
  group('Audit Remediation Regression Tests', () {
    test('ApiClient.sanitizeUriForLog redacts credentials and preserves non-sensitive params', () {
      final uri = Uri.parse(
        'https://api.bilibili.com/x/click-interface/web/heartbeat'
        '?bvid=BV1xx411c7mD&cid=12345&played_time=42&csrf=secret_jct&SESSDATA=secret_sess',
      );
      final sanitized = ApiClient.sanitizeUriForLog(uri);
      expect(sanitized, contains('bvid=BV1xx411c7mD'));
      expect(sanitized, contains('cid=12345'));
      expect(sanitized, contains('played_time=42'));
      expect(sanitized, isNot(contains('secret_jct')));
      expect(sanitized, isNot(contains('secret_sess')));
      expect(sanitized, contains('csrf=REDACTED'));
      expect(sanitized, contains('SESSDATA=REDACTED'));
    });

    test('TvPlaybackQueueResolver returns TvPlaybackNextNone when playMode is pauseAtEnd', () {
      final related = [
        const VideoItemModel(bvid: 'BV1next', cid: 2, title: 'Next'),
      ];
      for (final mode in TvPlaybackQueueMode.values) {
        final action = TvPlaybackQueueResolver.resolveNextOnCompleted(
          playMode: TvUgcPlayMode.pauseAtEnd,
          queueMode: mode,
          currentBvid: 'BV1curr',
          currentFeedIndex: 0,
          feedLength: 5,
          relatedVideos: related,
        );
        expect(action, isA<TvPlaybackNextNone>());
      }
    });

    testWidgets('TvFocusRuntime.clearGroupMemory clears scoped group memory using bare key', (
      tester,
    ) async {
      final topNode = FocusNode(debugLabel: 'top');
      final item0 = FocusNode(debugLabel: 'item0');
      final item1 = FocusNode(debugLabel: 'item1');
      addTearDown(() {
        topNode.dispose();
        item0.dispose();
        item1.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: TvFocusRoot(
            child: Scaffold(
              body: Column(
                children: [
                  TvFocusable(
                    stableKey: 'top.btn',
                    focusNode: topNode,
                    child: const SizedBox(width: 100, height: 48),
                  ),
                  TvFocusGroup(
                    stableKey: 'test.grid',
                    memoryKey: 'test.grid',
                    enter: TvEnterBehavior.restore,
                    child: Row(
                      children: [
                        TvFocusable(
                          stableKey: 'grid.item.0',
                          focusNode: item0,
                          autofocus: true,
                          child: const SizedBox(width: 100, height: 48),
                        ),
                        TvFocusable(
                          stableKey: 'grid.item.1',
                          focusNode: item1,
                          child: const SizedBox(width: 100, height: 48),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Move focus to item1 so group memory records item1.
      item1.requestFocus();
      await tester.pump();
      expect(item1.hasFocus, isTrue);

      // Leave group to topNode.
      topNode.requestFocus();
      await tester.pump();
      expect(topNode.hasFocus, isTrue);

      // Clear group memory with bare key (matching all real callers).
      TvFocusRuntime.current!.clearGroupMemory('test.grid');

      // Re-entering group should now fall back to item0 instead of item1.
      TvFocusRuntime.current!.focusGroupByKey('test.grid');
      await tester.pump();
      expect(item0.hasFocus, isTrue);
    });

    testWidgets('TvLivePlayer opens quality & detail via TvModalOverlayRoute and selects quality', (
      tester,
    ) async {
      int? selectedQn;
      await tester.pumpWidget(
        MaterialApp(
          home: TvFocusRoot(
            child: Scaffold(
              body: TvLivePlayer(
                roomId: 666,
                title: '测试直播间',
                uname: '测试主播',
                onlineCount: '1234',
                currentQn: 10000,
                qualities: const [
                  LiveQualityOption(qn: 10000, label: '原画'),
                  LiveQualityOption(qn: 400, label: '蓝光'),
                ],
                isPlaying: true,
                isLoading: false,
                isBuffering: false,
                renderVideoViewport: false,
                onTogglePlay: () {},
                onRefreshStream: () {},
                onSelectQuality: (qn) => selectedQn = qn,
                onToggleDebugOverlay: () {},
                onRetry: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open controls with Menu key.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.contextMenu);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.contextMenu);
      await tester.pumpAndSettle();

      expect(find.text('LIVE · 原画'), findsOneWidget);

      // Navigate right to quality button (play -> refresh -> quality).
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();

      // Modal route should display quality options including 蓝光.
      expect(find.text('蓝光'), findsOneWidget);

      // Select second option (蓝光).
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();

      expect(selectedQn, 400);
    });

    testWidgets('TvUgcPlayer hides interaction action buttons when callbacks are null (PGC mode)', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: TvFocusRoot(
              child: Scaffold(
                body: TvUgcPlayer(
                  data: const TvUgcPlayerData(
                    bvid: 'BV1pgc',
                    cid: 100,
                    title: '测试番剧',
                    isPlaying: true,
                    isLoading: false,
                    isBuffering: false,
                    position: Duration(seconds: 10),
                    duration: Duration(seconds: 120),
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
                  renderVideoViewport: false,
                  initialShowControls: true,
                  autoLoadCompanion: false,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.thumb_up_outlined), findsNothing);
      expect(find.byIcon(Icons.thumb_down_outlined), findsNothing);
      expect(find.byIcon(Icons.monetization_on_outlined), findsNothing);
      expect(find.byIcon(Icons.star_outline_rounded), findsNothing);
      expect(find.byIcon(Icons.share_rounded), findsOneWidget);
      expect(find.byIcon(Icons.info_outline_rounded), findsOneWidget);
    });

    testWidgets('TvLivePlayer quality sheet focuses active non-zero quality and restores trigger focus on close', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: TvFocusRoot(
            child: Scaffold(
              body: TvLivePlayer(
                roomId: 777,
                title: '清晰度焦点测试',
                uname: '主播',
                onlineCount: '500',
                currentQn: 400,
                qualities: const [
                  LiveQualityOption(qn: 10000, label: '原画'),
                  LiveQualityOption(qn: 400, label: '蓝光'),
                  LiveQualityOption(qn: 250, label: '超清'),
                ],
                isPlaying: true,
                isLoading: false,
                isBuffering: false,
                renderVideoViewport: false,
                onTogglePlay: () {},
                onRefreshStream: () {},
                onSelectQuality: (_) {},
                onToggleDebugOverlay: () {},
                onRetry: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open controls and navigate to quality button.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.contextMenu);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.contextMenu);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(TvFocusRuntime.current?.currentTargetKey, 'live.act.quality');

      // Open quality modal: active quality (qn 400) should receive initial focus, not index 0.
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(TvFocusRuntime.current?.currentTargetKey, 'live.qn.400');

      // Press Back to close modal: focus should return to the triggering quality button.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(TvFocusRuntime.current?.currentTargetKey, 'live.act.quality');
    });

    test('UgcVideoCompanionNotifier calls real favorite API and rolls back favorite/triple on failure', () async {
      final repo = _FakeFailingCompanionRepo();
      final container = ProviderContainer(
        overrides: [playerRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      // Keep autoDispose provider alive and allow microtask _loadAll() to complete.
      final sub = container.listen(
        ugcVideoCompanionProvider('BV1audit'),
        (_, _) {},
      );
      addTearDown(sub.close);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      final notifier = container.read(
        ugcVideoCompanionProvider('BV1audit').notifier,
      );
      expect(container.read(ugcVideoCompanionProvider('BV1audit')).aid, 9527);

      // Favorite fails -> rolls back hasFav to false.
      await notifier.toggleFavorite();
      expect(repo.toggleFavoriteCalls, 1);
      expect(container.read(ugcVideoCompanionProvider('BV1audit')).hasFav, isFalse);

      // Favorite succeeds -> keeps hasFav true.
      repo.favResult = true;
      await notifier.toggleFavorite();
      expect(repo.toggleFavoriteCalls, 2);
      expect(container.read(ugcVideoCompanionProvider('BV1audit')).hasFav, isTrue);

      // Triple fails -> rolls back hasLike/hasCoin to false and keeps prior hasFav true.
      repo.tripleResult = false;
      await notifier.doTriple();
      final afterTriple = container.read(ugcVideoCompanionProvider('BV1audit'));
      expect(afterTriple.hasLike, isFalse);
      expect(afterTriple.hasCoin, isFalse);
      expect(afterTriple.hasFav, isTrue);
    });
  });
}
