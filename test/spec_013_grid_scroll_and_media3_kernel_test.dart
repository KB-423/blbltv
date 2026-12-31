import 'dart:async';

import 'package:bili_tv/core/player/global_player_manager.dart';
import 'package:bili_tv/core/player/playback_session.dart';
import 'package:bili_tv/core/player/tv_player_backend.dart';
import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeMedia3Backend implements TvPlayerBackend {
  final StreamController<TvBackendEvent> _controller = StreamController<TvBackendEvent>.broadcast();

  final List<Map<String, dynamic>> mountCalls = [];
  int stopCount = 0;
  double lastVolume = -1;
  int currentEpoch = 0;

  @override
  Stream<TvBackendEvent> get events => _controller.stream;

  void emit(TvBackendEvent event) {
    if (!_controller.isClosed) _controller.add(event);
  }

  @override
  Future<void> mountMedia({
    required int epoch,
    required String videoUrl,
    String? audioUrl,
    List<String> videoFallbackUrls = const <String>[],
    List<String> audioFallbackUrls = const <String>[],
    Map<String, String> headers = const {},
    Duration startPosition = Duration.zero,
    bool autoPlay = true,
    bool isLive = false,
    double volume = 100.0,
    double rate = 1.0,
    BoxFit fit = BoxFit.contain,
    int videoWidth = 0,
    int videoHeight = 0,
    bool useHdr = false,
  }) async {
    currentEpoch = epoch;
    lastVolume = volume;
    mountCalls.add({
      'epoch': epoch,
      'videoUrl': videoUrl,
      'audioUrl': audioUrl,
      'volume': volume,
      'autoPlay': autoPlay,
      'useHdr': useHdr,
    });
  }

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> stop({bool hideSurface = true}) async {
    stopCount++;
  }

  @override
  Future<void> seekTo(Duration position) async {}

  @override
  Future<void> setVolume(double volume) async {
    lastVolume = volume;
  }

  @override
  Future<void> setRate(double rate) async {}

  @override
  Future<void> setSurfaceFit(BoxFit fit) async {}

  @override
  Future<void> setSurfaceVisible(bool visible) async {}

  @override
  Future<void> dispose() async {
    await _controller.close();
  }
}

void main() {
  group('SPEC-013: 网格 D-Pad 自动滚动与 Media3 单例并发原子性测试', () {
    testWidgets('TvFocusGroup + GridView.builder 连续按向下键可滚动突破首屏并持续下移焦点', (tester) async {
      final scrollController = ScrollController();
      int? focusedIndex;

      await tester.pumpWidget(
        MaterialApp(
          home: TvFocusRoot(
            child: Scaffold(
              body: SizedBox(
                width: 900,
                height: 500,
                child: TvFocusGroup(
                  id: TvFocusId.regionLiveGrid,
                  verticalEdge: TvEdgeBehavior.stop,
                  child: GridView.builder(
                    controller: scrollController,
                    scrollCacheExtent: const ScrollCacheExtent.pixels(720),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      childAspectRatio: 1.2,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                    ),
                    itemCount: 18,
                    itemBuilder: (context, index) {
                      return TvFocusable(
                        autofocus: index == 0,
                        onFocusChange: (focused) {
                          if (focused) focusedIndex = index;
                        },
                        child: Container(
                          color: Colors.blueGrey,
                          alignment: Alignment.center,
                          child: Text('Item $index'),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(focusedIndex, 0);
      expect(scrollController.offset, 0.0);

      // 连续向下按 4 次，跨过 500px 视口进入后续行
      for (int i = 0; i < 4; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
      }

      expect(focusedIndex, isNotNull);
      expect(focusedIndex!, greaterThanOrEqualTo(9));
      expect(scrollController.offset, greaterThan(0.0));
      scrollController.dispose();
    });

    test('claimPlayer 强制复位音量 100.0，旧页面 stopAudioFor 无法误杀新所有者，且过期 epoch 首帧事件被拦截', () async {
      final fakeBackend = _FakeMedia3Backend();
      GlobalPlayerManager.debugOverrideBackend = fakeBackend;

      final container = ProviderContainer();
      addTearDown(() {
        GlobalPlayerManager.debugOverrideBackend = null;
        container.dispose();
      });

      final manager = container.read(globalPlayerManagerProvider.notifier);

      // 1. 全屏播放器绑定并静音退出
      final playerEpoch = await manager.bindOwner('player:BV1');
      await manager.mountMedia(
        ownerId: 'player:BV1',
        epoch: playerEpoch,
        videoUrl: 'https://v/1.m4s',
        audioUrl: 'https://a/1.m4s',
      );
      manager.stopAudio();
      await Future<void>.delayed(Duration.zero);

      // 2. 推荐流抢占播放器：必须强制复位 volume = 100.0
      await manager.claimPlayer(
        ownerId: 'recommend',
        session: const PlaybackSession(
          sessionId: 'rec_1',
          ownerId: 'recommend',
          videoUrl: 'https://v/rec.m4s',
          audioUrl: 'https://a/rec.m4s',
        ),
      );

      expect(fakeBackend.lastVolume, 100.0);
      expect(container.read(globalPlayerManagerProvider).volume, 100.0);
      expect(container.read(globalPlayerManagerProvider).activeOwnerId, 'recommend');
      expect(container.read(globalPlayerManagerProvider).isFirstFrameRendered, isFalse);

      // 3. 过时的全屏播放器 dispose 调用 stopAudioFor('player:BV1')，绝不能误杀推荐流
      final stopBefore = fakeBackend.stopCount;
      manager.stopAudioFor('player:BV1');
      await Future<void>.delayed(Duration.zero);
      expect(fakeBackend.stopCount, stopBefore);
      expect(container.read(globalPlayerManagerProvider).isPlaying, isTrue);

      // 4. 过时 epoch 的 firstFrame 事件不得掀开当前封面
      fakeBackend.emit(TvBackendEvent(type: TvBackendEventType.firstFrame, epoch: playerEpoch));
      await Future<void>.delayed(Duration.zero);
      expect(container.read(globalPlayerManagerProvider).isFirstFrameRendered, isFalse);

      // 5. 当前 epoch 的 firstFrame 事件精确掀开封面
      fakeBackend.emit(
        TvBackendEvent(
          type: TvBackendEventType.firstFrame,
          epoch: fakeBackend.currentEpoch,
          videoWidth: 1920,
          videoHeight: 1080,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(container.read(globalPlayerManagerProvider).isFirstFrameRendered, isTrue);
    });

    test('mountMedia 与 claimPlayer 正确透传 useHdr 标记给底层播放后端', () async {
      final fakeBackend = _FakeMedia3Backend();
      GlobalPlayerManager.debugOverrideBackend = fakeBackend;

      final container = ProviderContainer();
      addTearDown(() {
        GlobalPlayerManager.debugOverrideBackend = null;
        container.dispose();
      });

      final manager = container.read(globalPlayerManagerProvider.notifier);

      final hdrEpoch = await manager.bindOwner('player:HDR');
      await manager.mountMedia(
        ownerId: 'player:HDR',
        epoch: hdrEpoch,
        videoUrl: 'https://v/hdr.m4s',
        useHdr: true,
      );
      expect(fakeBackend.mountCalls.last['useHdr'], isTrue);

      final sdrEpoch = await manager.bindOwner('player:SDR');
      await manager.mountMedia(
        ownerId: 'player:SDR',
        epoch: sdrEpoch,
        videoUrl: 'https://v/sdr.m4s',
        useHdr: false,
      );
      expect(fakeBackend.mountCalls.last['useHdr'], isFalse);

      await manager.claimPlayer(
        ownerId: 'recommend',
        session: const PlaybackSession(
          sessionId: 'rec_hdr10',
          ownerId: 'recommend',
          videoUrl: 'https://v/rec_hdr10.m4s',
          quality: 125,
        ),
      );
      expect(fakeBackend.mountCalls.last['useHdr'], isTrue);

      await manager.claimPlayer(
        ownerId: 'recommend',
        session: const PlaybackSession(
          sessionId: 'rec_dv',
          ownerId: 'recommend',
          videoUrl: 'https://v/rec_dv.m4s',
          quality: 126,
        ),
      );
      expect(fakeBackend.mountCalls.last['useHdr'], isTrue);

      await manager.claimPlayer(
        ownerId: 'recommend',
        session: const PlaybackSession(
          sessionId: 'rec_4k',
          ownerId: 'recommend',
          videoUrl: 'https://v/rec_4k.m4s',
          quality: 120,
        ),
      );
      expect(fakeBackend.mountCalls.last['useHdr'], isFalse);
    });
  });
}
