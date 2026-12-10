import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/features/player/presentation/ugc/tv_ugc_control_overlay.dart';
import 'package:bili_tv/features/player/presentation/ugc/tv_ugc_player.dart';
import 'package:bili_tv/features/player/presentation/ugc/tv_ugc_player_contract.dart';
import 'package:bili_tv/features/player/presentation/ugc/tv_ugc_right_option_stack.dart';
import 'package:bili_tv/models/video/play_url_model.dart';
import 'package:bili_tv/models/video/video_collection_model.dart';
import 'package:bili_tv/models/video/video_item_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

VideoItemModel _sampleVideo(String bvid, String title) {
  return VideoItemModel(
    bvid: bvid,
    cid: 1001,
    title: title,
    pic: '',
    owner: const VideoOwner(mid: 1, name: '测试UP主'),
  );
}

void main() {
  testWidgets(
    'TvUgcPlayer OK-key 3-state machine: playing->pause+overlay, progress OK->hide+play, paused+hidden->play without overlay',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      bool isPlaying = true;
      late StateSetter setHostState;
      final canvasNode = FocusNode(debugLabel: 'test.canvas');
      addTearDown(canvasNode.dispose);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData.dark(),
            builder: TvFocusRoot.wrap(),
            home: StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                return Scaffold(
                  body: TvUgcPlayer(
                    renderVideoViewport: false,
                    active: true,
                    canvasFocusNode: canvasNode,
                    data: TvUgcPlayerData(
                      bvid: 'BV1TEST0001',
                      cid: 0,
                      title: '测试投稿标题',
                      onlineCount: '1234人在看',
                      isPlaying: isPlaying,
                      position: const Duration(seconds: 30),
                      duration: const Duration(minutes: 5),
                      qualities: const [VideoQualityItem(qn: 80, desc: '1080P 高清')],
                    ),
                    actions: TvUgcPlayerActions(
                      onPlay: () => setHostState(() => isPlaying = true),
                      onPause: () => setHostState(() => isPlaying = false),
                      onSeekTo: (_) {},
                      onSeekBySeconds: (_) {},
                      onSelectQuality: (_) {},
                      onSelectSpeed: (_) {},
                      onSelectPlayMode: (_) {},
                      onSelectVideo: (_) {},
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );

      canvasNode.requestFocus();
      await tester.pumpAndSettle();
      expect(find.byType(TvUgcControlOverlay), findsNothing);

      // 1. Playing & hidden -> OK pauses & shows overlay with focus on progress bar
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(isPlaying, isFalse);
      expect(find.byType(TvUgcControlOverlay), findsOneWidget);
      expect(TvFocusRuntime.current?.currentTargetKey, 'ugc.progress.bar');
      expect(find.text('测试投稿标题'), findsOneWidget);
      expect(find.text('1234人在看'), findsOneWidget);

      // 2. Overlay shown & focus on progress bar -> OK hides overlay & resumes playing
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(isPlaying, isTrue);
      expect(find.byType(TvUgcControlOverlay), findsNothing);

      // 3. Paused & hidden -> OK resumes directly WITHOUT showing overlay
      setHostState(() => isPlaying = false);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(isPlaying, isTrue);
      expect(find.byType(TvUgcControlOverlay), findsNothing);
    },
  );

  testWidgets(
    'TvUgcPlayer circular-to-pill expansion, bottom card-group paging, and right-side Level-1 -> Level-2 stack',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      TvUgcPlayMode playMode = TvUgcPlayMode.sequential;
      late StateSetter setHostState;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData.dark(),
            builder: TvFocusRoot.wrap(),
            home: StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                return TvBackRoot(
                  allowNativePopWhenUnhandled: false,
                  child: Scaffold(
                    body: TvUgcPlayer(
                      renderVideoViewport: false,
                      active: true,
                      initialShowControls: true,
                      data: TvUgcPlayerData(
                        bvid: 'BV1COL0001',
                        cid: 0,
                        title: '合集测试视频',
                        onlineCount: '888人在看',
                        isPlaying: false,
                        position: const Duration(seconds: 45),
                        duration: const Duration(minutes: 10),
                        currentQn: 80,
                        qualities: const [
                          VideoQualityItem(qn: 80, desc: '1080P 高清'),
                          VideoQualityItem(qn: 64, desc: '720P 高清'),
                        ],
                        ugcSeason: VideoCollectionModel(
                          id: 9,
                          title: '测试合集',
                          items: [_sampleVideo('BV1COL0001', '合集第一集')],
                        ),
                        playMode: playMode,
                        cardGroups: [
                          TvUgcCardGroup(
                            id: 'related',
                            title: '相关推荐',
                            items: [
                              _sampleVideo('BV1REC0001', '推荐视频A'),
                              _sampleVideo('BV1REC0002', '推荐视频B'),
                            ],
                          ),
                        ],
                      ),
                      actions: TvUgcPlayerActions(
                        onPlay: () {},
                        onPause: () {},
                        onSeekTo: (_) {},
                        onSeekBySeconds: (_) {},
                        onSelectQuality: (_) {},
                        onSelectSpeed: (_) {},
                        onSelectPlayMode: (m) => setHostState(() => playMode = m),
                        onSelectVideo: (_) {},
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));

      // Initially focus is on progress bar; circular action buttons do not show expanded labels yet
      expect(TvFocusRuntime.current?.currentTargetKey, 'ugc.progress.bar');
      expect(find.text('追更'), findsNothing);

      // Press Up to move into action row -> expands focused circular button into pill with text
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump(const Duration(milliseconds: 260));
      final focusedAct = TvFocusRuntime.current?.currentTargetKey ?? '';
      expect(focusedAct.startsWith('ugc.act.'), isTrue);

      // Move back down to progress bar, then down to function row, then down to card group
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 260));
      expect(TvFocusRuntime.current?.currentTargetKey, 'ugc.progress.bar');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 260));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 280));
      expect(TvFocusRuntime.current?.currentTargetKey, 'ugc.rec.related.BV1REC0001');

      // Press Back -> returns to Block 0 progress bar
      expect(TvBackDispatcher.instance.handleTopBack(), isTrue);
      await tester.pump(const Duration(milliseconds: 280));
      expect(TvFocusRuntime.current?.currentTargetKey, 'ugc.progress.bar');

      // Navigate down to function row, move right to '设置' (ugc.fn.settings), open right stack
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 200));
      for (var i = 0; i < 6; i++) {
        if (TvFocusRuntime.current?.currentTargetKey == 'ugc.fn.settings') {
          break;
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump(const Duration(milliseconds: 120));
      }
      expect(TvFocusRuntime.current?.currentTargetKey, 'ugc.fn.settings');

      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));

      // Right stack opens AND bottom control overlay is hidden!
      expect(find.byType(TvUgcRightOptionStack), findsOneWidget);
      expect(find.byType(TvUgcControlOverlay), findsNothing);
      expect(find.textContaining('播放方式'), findsOneWidget);

      // Select '播放方式' -> Level 2 pushes over Level 1
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));
      expect(find.text('单集循环'), findsOneWidget);
      expect(find.textContaining('线路选择'), findsNothing);

      // Press Back -> pops Level 2 back to Level 1
      expect(TvBackDispatcher.instance.handleTopBack(), isTrue);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));
      expect(find.textContaining('线路选择'), findsOneWidget);

      // Press Back again -> closes right stack and restores bottom control overlay
      expect(TvBackDispatcher.instance.handleTopBack(), isTrue);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));
      expect(find.byType(TvUgcRightOptionStack), findsNothing);
      expect(find.byType(TvUgcControlOverlay), findsOneWidget);
    },
  );

  testWidgets('TvUgcPlayer long-press OK triggers 2x>> speed boost and restores on release', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    double speed = 1.0;
    int pauseCount = 0;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: StatefulBuilder(
            builder: (context, setHostState) {
              return TvFocusRoot(
                child: Scaffold(
                  body: TvUgcPlayer(
                    renderVideoViewport: false,
                    data: TvUgcPlayerData(
                      bvid: 'BV1BOOST001',
                      cid: 202,
                      title: '倍速长按测试',
                      isPlaying: true,
                      position: const Duration(seconds: 12),
                      duration: const Duration(minutes: 4),
                      speed: speed,
                    ),
                    actions: TvUgcPlayerActions(
                      onPlay: () {},
                      onPause: () => pauseCount++,
                      onSeekTo: (_) {},
                      onSeekBySeconds: (_) {},
                      onSelectQuality: (_) {},
                      onSelectSpeed: (s) => setHostState(() => speed = s),
                      onSelectPlayMode: (_) {},
                      onSelectVideo: (_) {},
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Hold OK down past 380ms threshold
    await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
    await tester.pump(const Duration(milliseconds: 450));

    expect(speed, 2.0);
    expect(find.text('2x>>'), findsOneWidget);
    expect(pauseCount, 0);

    // Release OK -> restores speed to 1.0 without pausing or opening overlay
    await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
    await tester.pump(const Duration(milliseconds: 100));

    expect(speed, 1.0);
    expect(find.text('2x>>'), findsNothing);
    expect(find.byType(TvUgcControlOverlay), findsNothing);
    expect(pauseCount, 0);
  });

  testWidgets(
    'TvUgcPlayer right-stack Back works through root TvBackRoot and card groups remember focus on Up/Down',
    (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: TvFocusRoot(
              child: TvBackRoot(
                child: Scaffold(
                  body: TvUgcPlayer(
                    renderVideoViewport: false,
                    initialShowControls: true,
                    data: TvUgcPlayerData(
                      bvid: 'BV1MEM0001',
                      cid: 303,
                      title: '焦点记忆与返回测试',
                      isPlaying: false,
                      position: const Duration(seconds: 20),
                      duration: const Duration(minutes: 5),
                      cardGroups: [
                        TvUgcCardGroup(
                          id: 'related',
                          title: '相关推荐',
                          items: [
                            for (var i = 1; i <= 5; i++) _sampleVideo('BV1REL000$i', '相关视频$i'),
                          ],
                        ),
                        TvUgcCardGroup(
                          id: 'up_works',
                          title: 'UP主更多作品',
                          items: [
                            for (var i = 1; i <= 5; i++) _sampleVideo('BV1UP000$i', 'UP视频$i'),
                          ],
                        ),
                      ],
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
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));

      // 1. Open right-side Settings stack -> verify root TvBackRoot sees active handler
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 160));
      for (var i = 0; i < 6; i++) {
        if (TvFocusRuntime.current?.currentTargetKey == 'ugc.fn.settings') {
          break;
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));
      expect(find.byType(TvUgcRightOptionStack), findsOneWidget);

      // Push Level 2 ('播放方式')
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));
      expect(find.text('单集循环'), findsOneWidget);

      // Simulate Android KEYCODE_BACK via root scope '__tv_focus_root__'
      expect(TvBackDispatcher.instance.hasEnabledHandlerFor('__tv_focus_root__'), isTrue);
      expect(TvBackDispatcher.instance.handleTopBack(ownerScopeKey: '__tv_focus_root__'), isTrue);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));
      expect(find.textContaining('线路选择'), findsOneWidget);

      // Second Back closes right stack back to control overlay
      expect(TvBackDispatcher.instance.handleTopBack(ownerScopeKey: '__tv_focus_root__'), isTrue);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));
      expect(find.byType(TvUgcRightOptionStack), findsNothing);
      expect(find.byType(TvUgcControlOverlay), findsOneWidget);

      // 2. Navigate down into 'related', move right to #2
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 180));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 280));
      expect(TvFocusRuntime.current?.currentTargetKey, 'ugc.rec.related.BV1REL0001');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump(const Duration(milliseconds: 180));
      expect(TvFocusRuntime.current?.currentTargetKey, 'ugc.rec.related.BV1REL0002');

      // 3. Move down into 'up_works', move right twice to #3
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 280));
      expect(TvFocusRuntime.current?.currentTargetKey, 'ugc.rec.up_works.BV1UP0001');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump(const Duration(milliseconds: 160));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump(const Duration(milliseconds: 160));
      expect(TvFocusRuntime.current?.currentTargetKey, 'ugc.rec.up_works.BV1UP0003');

      // 4. Press Up -> MUST NOT lose focus and MUST restore remembered 'BV1REL0002'
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump(const Duration(milliseconds: 280));
      expect(TvFocusRuntime.current?.currentTargetKey, 'ugc.rec.related.BV1REL0002');

      // 5. Press Down -> MUST restore remembered 'BV1UP0003'
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 280));
      expect(TvFocusRuntime.current?.currentTargetKey, 'ugc.rec.up_works.BV1UP0003');

      // 6. Press Up twice -> returns cleanly to progress bar
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump(const Duration(milliseconds: 280));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump(const Duration(milliseconds: 280));
      expect(TvFocusRuntime.current?.currentTargetKey, 'ugc.progress.bar');
    },
  );
}
