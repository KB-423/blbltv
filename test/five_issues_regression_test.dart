import 'package:bili_tv/core/danmaku/danmaku_repository.dart';
import 'package:bili_tv/core/network/api_client.dart';
import 'package:bili_tv/core/storage/storage_service.dart';
import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/features/player/presentation/ugc/tv_ugc_player.dart';
import 'package:bili_tv/features/player/presentation/ugc/tv_ugc_player_contract.dart';
import 'package:bili_tv/features/user/presentation/providers/user_content_provider.dart';
import 'package:bili_tv/features/user/presentation/widgets/tv_favorites_tab.dart';
import 'package:bili_tv/models/user/user_favorite_model.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FlakyDanmakuAdapter implements HttpClientAdapter {
  int segCalls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    segCalls++;
    if (segCalls == 1) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionTimeout,
        message: 'simulated transient timeout',
      );
    }
    return ResponseBody.fromBytes(const <int>[], 200);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('Five Issues Regression Tests', () {
    testWidgets(
      'TvUgcPlayer Left/Right on canvas opens control overlay on progress bar and supports long-press seek',
      (tester) async {
        final seekTargets = <Duration>[];
        final seekDeltas = <int>[];

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              home: TvFocusRoot(
                child: Scaffold(
                  body: TvUgcPlayer(
                    data: const TvUgcPlayerData(
                      bvid: 'BV1seektest',
                      cid: 101,
                      title: '进度条长按测试',
                      isPlaying: true,
                      isLoading: false,
                      isBuffering: false,
                      position: Duration(seconds: 60),
                      duration: Duration(seconds: 600),
                    ),
                    actions: TvUgcPlayerActions(
                      onPlay: () {},
                      onPause: () {},
                      onSeekTo: seekTargets.add,
                      onSeekBySeconds: seekDeltas.add,
                      onSelectQuality: (_) {},
                      onSelectSpeed: (_) {},
                      onSelectPlayMode: (_) {},
                      onSelectVideo: (_) {},
                    ),
                    renderVideoViewport: false,
                    autoLoadCompanion: false,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Pure playback: pressing Right opens overlay focused on progress bar without canvas private seek.
        expect(TvFocusRuntime.current?.currentTargetKey, 'ugc.player.canvas');
        await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();

        expect(seekDeltas, isEmpty);
        expect(TvFocusRuntime.current?.currentTargetKey, 'ugc.progress.bar');

        // 2. Long-press Right on progress bar accelerates seek and commits on KeyUp.
        await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pump(const Duration(milliseconds: 260));
        await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump(const Duration(milliseconds: 300));

        expect(seekTargets, isNotEmpty);
        expect(seekTargets.last.inSeconds, greaterThan(70));
      },
    );

    testWidgets(
      'TvFavoritesTab moves focus from left folder list to right content grid and back',
      (tester) async {
        const folders = [
          UserFavFolder(id: 1, title: '默认收藏夹', mediaCount: 2),
          UserFavFolder(id: 2, title: '稍后精看', mediaCount: 1),
        ];
        const items = [
          UserFavItem(
            id: 1001,
            bvid: 'BV1fav1',
            title: '很长的测试收藏视频标题用于验证两行完整显示不被裁切',
            cover: '',
            duration: 180,
            upperName: '测试UP',
          ),
          UserFavItem(
            id: 1002,
            bvid: 'BV1fav2',
            title: '第二个收藏视频',
            cover: '',
            duration: 240,
            upperName: '测试UP2',
          ),
        ];

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              userFavFoldersProvider.overrideWith((ref) async => folders),
              userFavResourcesProvider(1).overrideWith((ref) async => items),
            ],
            child: const MaterialApp(
              home: TvFocusRoot(
                child: Scaffold(
                  body: SizedBox(
                    width: 960,
                    height: 540,
                    child: TvFavoritesTab(),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        // Focus first folder on the left.
        expect(
          TvFocusRuntime.current?.focusTargetByKey('user.favorites.folder.1'),
          isTrue,
        );
        await tester.pump();
        expect(
          TvFocusRuntime.current?.currentTargetKey,
          'user.favorites.folder.1',
        );

        // Press Right -> focus moves into right-hand content grid.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          TvFocusRuntime.current?.currentTargetKey,
          'user.favorite.BV1fav1',
        );

        // Press Left -> focus returns cleanly to left folder list.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          TvFocusRuntime.current?.currentTargetKey,
          'user.favorites.folder.1',
        );
      },
    );

    test(
      'DanmakuRepository does not cache failed segment fetches so retries can recover',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final apiClient = ApiClient(StorageService(prefs));
        final adapter = _FlakyDanmakuAdapter();
        apiClient.dio.httpClientAdapter = adapter;

        final repo = DanmakuRepository(apiClient);

        // First attempt fails -> succeeded == false and must NOT be cached.
        final first = await repo.fetchSegmentResult(cid: 99999, segmentIndex: 2);
        expect(first.succeeded, isFalse);
        expect(adapter.segCalls, 1);

        // Second attempt actually hits network again and succeeds.
        final second = await repo.fetchSegmentResult(cid: 99999, segmentIndex: 2);
        expect(second.succeeded, isTrue);
        expect(adapter.segCalls, 2);

        // Third attempt is served from cache.
        final third = await repo.fetchSegmentResult(cid: 99999, segmentIndex: 2);
        expect(third.succeeded, isTrue);
        expect(adapter.segCalls, 2);
      },
    );

    testWidgets(
      'Holding Left at 00:00 on progress bar keeps focus locked on ugc.progress.bar',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              home: TvFocusRoot(
                child: Scaffold(
                  body: TvUgcPlayer(
                    data: const TvUgcPlayerData(
                      bvid: 'BV1leftlock',
                      cid: 102,
                      title: '零点左键锁焦测试',
                      isPlaying: true,
                      isLoading: false,
                      isBuffering: false,
                      position: Duration.zero,
                      duration: Duration(seconds: 300),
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
        expect(TvFocusRuntime.current?.currentTargetKey, 'ugc.progress.bar');

        // Repeatedly hold Left at 00:00: focus must never escape ugc.progress.bar.
        await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pump(const Duration(milliseconds: 350));
        await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pump(const Duration(milliseconds: 250));

        expect(TvFocusRuntime.current?.currentTargetKey, 'ugc.progress.bar');
      },
    );

    test(
      'TvBackDispatcher suppresses trailing system back after modal KeyDown pop',
      () {
        TvBackDispatcher.instance.resetDebounceForTest();
        expect(TvBackDispatcher.instance.consumeSuppressedSystemBack(), isFalse);

        TvBackDispatcher.instance.suppressTrailingSystemBack(
          const Duration(milliseconds: 280),
        );
        // First trailing system pop is suppressed and consumed.
        expect(TvBackDispatcher.instance.consumeSuppressedSystemBack(), isTrue);
        // Subsequent genuine Back press is NOT suppressed.
        expect(TvBackDispatcher.instance.consumeSuppressedSystemBack(), isFalse);
      },
    );
  });
}
