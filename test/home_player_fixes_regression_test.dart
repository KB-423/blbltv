import 'dart:async';

import 'package:bili_tv/core/player/global_player_manager.dart';
import 'package:bili_tv/core/player/playback_session.dart';
import 'package:bili_tv/core/player/tv_player_backend.dart';
import 'package:bili_tv/core/storage/storage_service.dart';
import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/features/home/presentation/providers/home_provider.dart';
import 'package:bili_tv/features/home/presentation/providers/home_state.dart';
import 'package:bili_tv/features/home/presentation/providers/recommend_player_provider.dart';
import 'package:bili_tv/features/home/presentation/providers/recommend_player_state.dart';
import 'package:bili_tv/features/home/presentation/screens/tv_home_screen.dart';
import 'package:bili_tv/features/player/presentation/providers/player_provider.dart';
import 'package:bili_tv/features/player/presentation/providers/player_state.dart';
import 'package:bili_tv/features/player/presentation/screens/tv_player_screen.dart';
import 'package:bili_tv/features/player/presentation/ugc/ugc_video_companion_provider.dart';
import 'package:bili_tv/features/user/presentation/providers/auth_provider.dart';
import 'package:bili_tv/features/user/presentation/providers/auth_state.dart';
import 'package:bili_tv/models/video/video_item_model.dart';
import 'package:bili_tv/models/video/video_part_model.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StaticAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(isCheckingLogin: false);
}

class _TestFeedNotifier extends HomeFeedNotifier {
  @override
  HomeFeedState build() => const HomeFeedState(
        isLoading: false,
        videos: [
          VideoItemModel(
            id: 1,
            bvid: 'BVhome0',
            cid: 100,
            title: '推荐视频 0',
            pic: 'https://example.com/home0.jpg',
          ),
          VideoItemModel(
            id: 2,
            bvid: 'BVhome1',
            cid: 200,
            title: '推荐视频 1',
            pic: 'https://example.com/home1.jpg',
          ),
        ],
      );

  @override
  Future<void> loadMore() async {}
}

class _MultipartCompanionNotifier extends UgcVideoCompanionNotifier {
  _MultipartCompanionNotifier(super.bvid);

  @override
  UgcVideoCompanionState build() => UgcVideoCompanionState(
        bvid: bvid,
        parts: const [
          VideoPartItem(cid: 100, page: 1, part: '第一部分'),
          VideoPartItem(cid: 101, page: 2, part: '第二部分'),
        ],
      );
}

class _SpyRecommendPlayerNotifier extends RecommendPlayerNotifier {
  int playedIndex = -1;
  int selectedPartIndex = -1;

  _SpyRecommendPlayerNotifier({this.initialShowControls = false});

  final bool initialShowControls;

  @override
  RecommendPlayerState build() => RecommendPlayerState(
        currentVideo: const VideoItemModel(
          id: 1,
          bvid: 'BVhome0',
          cid: 100,
          title: '推荐视频 0',
          pic: 'https://example.com/home0.jpg',
        ),
        isPlaying: true,
        isLoading: false,
        isPurePlayback: initialShowControls,
        showControls: initialShowControls,
      );

  @override
  Future<void> resumePlayback() async {}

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
  Future<void> changePart(int partIndex) async {
    selectedPartIndex = partIndex;
    state = state.copyWith(isPurePlayback: true, showControls: false);
  }
}

class _StubPlayerNotifier extends PlayerNotifier {
  _StubPlayerNotifier(super.bvid);

  @override
  PlayerState build() => PlayerState(
        bvid: bvid,
        title: '目标相关推荐视频',
        isLoading: true,
        isPlaying: false,
      );

  @override
  void disposePlayer() {}
}

class _RecordingBackend implements TvPlayerBackend {
  final StreamController<TvBackendEvent> _events =
      StreamController<TvBackendEvent>.broadcast();
  final List<String> mountedUrls = [];
  int lastEpoch = 0;

  @override
  Stream<TvBackendEvent> get events => _events.stream;

  void emitFirstFrame(int epoch) {
    _events.add(
      TvBackendEvent(
        type: TvBackendEventType.firstFrame,
        epoch: epoch,
        videoWidth: 1920,
        videoHeight: 1080,
        firstFrameRendered: true,
      ),
    );
  }

  @override
  Future<void> mountMedia({
    required int epoch,
    required String videoUrl,
    String? audioUrl,
    List<String> videoFallbackUrls = const <String>[],
    List<String> audioFallbackUrls = const <String>[],
    Map<String, String> headers = const <String, String>{},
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
    lastEpoch = epoch;
    mountedUrls.add(videoUrl);
  }

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> stop({bool hideSurface = true}) async {}

  @override
  Future<void> seekTo(Duration position) async {}

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> setRate(double rate) async {}

  @override
  Future<void> setSurfaceFit(BoxFit fit) async {}

  @override
  Future<void> setSurfaceVisible(bool visible) async {}

  @override
  Future<void> dispose() async {
    await _events.close();
  }
}

void main() {
  testWidgets('recommend rail focus move does not auto-switch; requires OK', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final spyNotifier = _SpyRecommendPlayerNotifier();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(StorageService(prefs)),
          homeFeedProvider.overrideWith(_TestFeedNotifier.new),
          recommendPlayerProvider.overrideWith(() => spyNotifier),
          ugcVideoCompanionProvider('BVhome0').overrideWith(
            () => _MultipartCompanionNotifier('BVhome0'),
          ),
          ugcVideoCompanionProvider('BVhome1').overrideWith(
            () => _MultipartCompanionNotifier('BVhome1'),
          ),
        ],
        child: MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: const TvHomeScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    // 按下方向键移动焦点到第 2 张卡片，等待 4 秒也不应自动切播
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    expect(spyNotifier.playedIndex, -1);

    // 按 OK 后才会切换播放第 2 张卡片
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();
    expect(spyNotifier.playedIndex, 1);
  });

  testWidgets('recommend player collection sheet selects multi-part episode', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final spyNotifier = _SpyRecommendPlayerNotifier(initialShowControls: true);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(StorageService(prefs)),
          homeFeedProvider.overrideWith(_TestFeedNotifier.new),
          recommendPlayerProvider.overrideWith(() => spyNotifier),
          ugcVideoCompanionProvider('BVhome0').overrideWith(
            () => _MultipartCompanionNotifier('BVhome0'),
          ),
          ugcVideoCompanionProvider('BVhome1').overrideWith(
            () => _MultipartCompanionNotifier('BVhome1'),
          ),
        ],
        child: MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: const TvHomeScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));

    // 点击第三排「合集」按钮打开右侧分P选集栈
    expect(find.text('合集'), findsOneWidget);
    await tester.tap(find.text('合集'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));

    expect(find.text('P2 第二部分'), findsOneWidget);
    await tester.tap(find.text('P2 第二部分'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));

    expect(spyNotifier.selectedPartIndex, 1);
  });

  testWidgets(
    'TvPlayerScreen shows target cover placeholder before first frame and hides after',
    (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final backend = _RecordingBackend();
      GlobalPlayerManager.debugOverrideBackend = backend;
      GlobalPlayerManager.debugDisableNativeChannel = true;
      addTearDown(() {
        GlobalPlayerManager.debugOverrideBackend = null;
        GlobalPlayerManager.debugDisableNativeChannel = false;
      });

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(StorageService(prefs)),
            authProvider.overrideWith(_StaticAuthNotifier.new),
            playerProvider('BVrelated1').overrideWith(
              () => _StubPlayerNotifier('BVrelated1'),
            ),
            ugcVideoCompanionProvider('BVrelated1').overrideWith(
              () => _MultipartCompanionNotifier('BVrelated1'),
            ),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              container = ProviderScope.containerOf(context);
              return MaterialApp(
                builder: TvFocusRoot.wrap(),
                home: const TvPlayerScreen(
                  bvid: 'BVrelated1',
                  coverUrl: 'https://example.com/related_cover.jpg',
                ),
              );
            },
          ),
        ),
      );
      await tester.pump();

      // 首帧未就绪前，应展示不透明目标占位层，阻断下层推荐页原视频封面透出
      expect(
        find.byKey(const ValueKey('standalone_player_cover_placeholder')),
        findsOneWidget,
      );

      // 模拟内核绑定并渲染首帧后，占位层自动消失
      final manager = container.read(globalPlayerManagerProvider.notifier);
      final epoch = await manager.bindOwner('player:BVrelated1');
      await manager.mountMedia(
        ownerId: 'player:BVrelated1',
        epoch: epoch,
        videoUrl: 'https://example.com/related.m4s',
      );
      backend.emitFirstFrame(epoch);
      await tester.pump();
      await tester.pump();

      expect(
        find.byKey(const ValueKey('standalone_player_cover_placeholder')),
        findsNothing,
      );
    },
  );

  test(
    'RecommendPlayerNotifier resumePlayback restores cached session after standalone player unbind',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final backend = _RecordingBackend();
      GlobalPlayerManager.debugOverrideBackend = backend;
      GlobalPlayerManager.debugDisableNativeChannel = true;
      addTearDown(() {
        GlobalPlayerManager.debugOverrideBackend = null;
        GlobalPlayerManager.debugDisableNativeChannel = false;
      });

      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(StorageService(prefs)),
          homeFeedProvider.overrideWith(_TestFeedNotifier.new),
        ],
      );
      addTearDown(container.dispose);

      final manager = container.read(globalPlayerManagerProvider.notifier);
      final recommendNotifier =
          container.read(recommendPlayerProvider.notifier);

      // 模拟推荐流已起播并缓存会话
      const homeVideo = VideoItemModel(
        id: 1,
        bvid: 'BVhome0',
        cid: 100,
        title: '推荐视频 0',
        pic: 'https://example.com/home0.jpg',
      );
      await manager.claimPlayer(
        ownerId: 'recommend',
        session: const PlaybackSession(
          sessionId: 'recommend_BVhome0',
          ownerId: 'recommend',
          currentVideo: homeVideo,
          videoUrl: 'https://example.com/home0.m4s',
          audioUrl: 'https://example.com/home0_a.m4s',
          lastPosition: Duration(seconds: 42),
          quality: 80,
          videoWidth: 1920,
          videoHeight: 1080,
        ),
      );

      // 模拟离开推荐流进入相关推荐独立播放页并退出解绑
      recommendNotifier.pauseAndStopAudio();
      final relatedEpoch = await manager.bindOwner('player:BVrelated1');
      await manager.mountMedia(
        ownerId: 'player:BVrelated1',
        epoch: relatedEpoch,
        videoUrl: 'https://example.com/related.m4s',
      );
      await manager.unbindOwner('player:BVrelated1');

      // 返回推荐页恢复原视频播放
      backend.mountedUrls.clear();
      await recommendNotifier.resumePlayback();

      expect(backend.mountedUrls, contains('https://example.com/home0.m4s'));
      expect(container.read(globalPlayerManagerProvider).activeOwnerId, 'recommend');
      expect(container.read(recommendPlayerProvider).isPlaying, isTrue);
    },
  );
}
