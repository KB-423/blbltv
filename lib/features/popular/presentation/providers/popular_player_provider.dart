import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/player/global_player_manager.dart';
import '../../../../core/player/playback_session.dart';
import '../../../../core/player/rail_video_binding.dart';
import '../../../../core/storage/storage_service.dart';
import '../../../../models/video/video_item_model.dart';
import '../../../home/presentation/providers/recommend_player_state.dart';
import '../../../main/presentation/providers/nav_rail_focus_provider.dart';
import '../../../player/data/repositories/player_repository.dart';
import '../../../player/presentation/ugc/tv_playback_queue.dart';
import '../../../player/presentation/ugc/tv_ugc_player_contract.dart';
import '../../../player/presentation/ugc/ugc_video_companion_provider.dart';
import 'popular_provider.dart';

/// 热门流全屏背景播放器状态机 (与推荐流统一使用全局单例内核)
class PopularPlayerNotifier extends Notifier<RecommendPlayerState> {
  static const String _ownerId = 'popular';

  Timer? _idleTimer;
  Timer? _hoverPlayTimer;
  TvPlaybackQueueMode _queueMode = TvPlaybackQueueMode.feedList;

  TvPlaybackQueueMode get queueMode => _queueMode;
  Timer? _heartbeatTimer;
  bool _isDisposed = false;
  bool _hasStartedInitialVideo = false;
  int _currentPlayToken = 0;

  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<bool>? _bufferingSub;
  StreamSubscription<bool>? _completedSub;
  StreamSubscription<String>? _errorSub;

  late final PlayerRepository _playerRepository;
  late final StorageService _storageService;

  GlobalPlayerManager get _kernel =>
      ref.read(globalPlayerManagerProvider.notifier);

  int get _currentIndex => RailVideoBinding.resolveIndex(
        ref.read(popularFeedProvider).videos,
        state.currentVideo,
      );

  Duration get currentPosition {
    final pos = _kernel.currentPositionFor(_ownerId);
    return pos > Duration.zero ? pos : state.position;
  }

  @override
  RecommendPlayerState build() {
    _isDisposed = false;
    _hasStartedInitialVideo = false;
    _playerRepository = ref.read(playerRepositoryProvider);
    _storageService = ref.read(storageServiceProvider);

    ref.onDispose(() {
      _stopAndDispose();
    });

    // 监听热门视频流数据：数据就绪后默认起播第 1 个视频（索引由 popularCurrentIndexProvider 被动派生）
    ref.listen(popularFeedProvider, (prev, next) {
      if (!_hasStartedInitialVideo && next.videos.isNotEmpty) {
        _hasStartedInitialVideo = true;
        Future.microtask(() => playAt(0));
      }
    });

    final initialVideos = ref.read(popularFeedProvider).videos;
    if (!_hasStartedInitialVideo && initialVideos.isNotEmpty) {
      _hasStartedInitialVideo = true;
      Future.microtask(() => playAt(0));
    }

    return const RecommendPlayerState();
  }

  void _cancelSubscriptions() {
    _posSub?.cancel();
    _durSub?.cancel();
    _playingSub?.cancel();
    _bufferingSub?.cancel();
    _completedSub?.cancel();
    _errorSub?.cancel();
  }

  void reportHistoryHeartbeat() {
    if (_isDisposed) return;
    try {
      final video = state.currentVideo;
      if (video != null && video.bvid.isNotEmpty && video.cid > 0) {
        _playerRepository.reportHeartbeat(
          bvid: video.bvid,
          cid: video.cid,
          playedTime: currentPosition.inSeconds,
          duration: state.duration.inSeconds,
        );
      }
    } catch (e) {
      debugPrint('[PopularPlayer] 心跳上报异常: $e');
    }
  }

  void pauseAndStopAudio() {
    if (_isDisposed) return;
    reportHistoryHeartbeat();
    if (ref.mounted) {
      state = state.copyWith(isPlaying: false, isLoading: false);
    }
    try {
      if (ref.mounted) {
        ref
            .read(globalPlayerManagerProvider.notifier)
            .releasePlayer('popular');
      }
    } catch (e) {
      debugPrint('[PopularPlayer] 释放播放器异常: $e');
    }
  }

  /// [SPEC-003] 从其他 Tab 切回热门页时恢复播放（原点断点自愈续播）
  /// [SPEC-003 & SPEC-008] 从其他 Tab 切回热门页时恢复播放（原点断点自愈续播）
  Future<void> resumePlayback() async {
    if (_isDisposed) return;
    if (state.isPlaying || state.isLoading) {
      return;
    }
    final globalManager = ref.read(globalPlayerManagerProvider.notifier);

    // 1. 若全局播放器中当前活跃会话正是热门页且流地址一致，直接原点继续播放，绝不重新拉流或重置流
    if (globalManager.state.activeOwnerId == 'popular' &&
        globalManager.state.activeSession?.videoUrl == state.currentPlayUrl &&
        state.currentPlayUrl.isNotEmpty) {
      await globalManager.play();
      return;
    }

    // 2. 优先从全局缓存的历史会话恢复 (含上次断点进度与流地址)
    final cached = globalManager.getCachedSession('popular');
    if (cached != null) {
      if (cached.currentVideo != null) {
        state = state.copyWith(
          currentVideo: cached.currentVideo,
          currentPlayUrl: cached.videoUrl ?? '',
          currentAudioUrl: cached.audioUrl ?? '',
          currentQn: cached.quality,
        );
      }
      await _setupController(
        cached.videoUrl ?? '',
        audioUrl: cached.audioUrl ?? '',
        targetQn: cached.quality,
        startPosition: cached.lastPosition,
      );
      return;
    }

    // 3. 其次若当前已有视频与拉流地址，重新挂载起播
    if (state.currentVideo != null && state.currentPlayUrl.isNotEmpty) {
      await _setupController(
        state.currentPlayUrl,
        audioUrl: state.currentAudioUrl,
        targetQn: state.currentQn,
        startPosition: state.position,
      );
      return;
    }

    // 4. 兜底：若有视频列表但未起播，且未启动初始视频，播放当前派生索引项
    final videos = ref.read(popularFeedProvider).videos;
    if (videos.isNotEmpty && !_hasStartedInitialVideo) {
      _hasStartedInitialVideo = true;
      final derived = _currentIndex;
      final targetIdx = (derived >= 0 && derived < videos.length) ? derived : 0;
      await playAt(targetIdx);
    }
  }

  void _stopAndDispose() {
    if (_isDisposed) return;
    reportHistoryHeartbeat();
    _isDisposed = true;

    _idleTimer?.cancel();
    _hoverPlayTimer?.cancel();
    _heartbeatTimer?.cancel();
    _cancelSubscriptions();

    try {
      if (ref.mounted) {
        ref
            .read(globalPlayerManagerProvider.notifier)
            .pauseAndCaptureCurrentSession();
      }
    } catch (e) {
      debugPrint('[PopularPlayer] 暂停捕获会话异常: $e');
    }
  }

  /// 取消 5 秒无操作纯享倒计时（当焦点离开视频流导轨进入顶栏时调用，SPEC-001）
  void cancelIdleTimer() {
    _idleTimer?.cancel();
    _idleTimer = null;
  }

  /// 彻底灭活所有自动化倒计时（当焦点移出视频流导轨时第 0 毫秒调用，SPEC-001）
  void cancelAllTimers() {
    cancelIdleTimer();
    cancelHoverPlay();
  }

  void resetIdleTimer() {
    _idleTimer?.cancel();
    if (!state.isPurePlayback && !state.showControls) {
      _idleTimer = Timer(const Duration(seconds: 5), () {
        if (!_isDisposed && ref.mounted) {
          enterPurePlayback();
        }
      });
    }
  }

  void scheduleHoverPlay(int index) {
    _hoverPlayTimer?.cancel();
    if (index < 0 || index == _currentIndex) return;
    final initialVideos = ref.read(popularFeedProvider).videos;
    if (index >= initialVideos.length) return;
    final targetBvid = initialVideos[index].bvid;

    _hoverPlayTimer = Timer(const Duration(seconds: 3), () {
      if (!_isDisposed && ref.mounted) {
        final videos = ref.read(popularFeedProvider).videos;
        final resolvedIndex = videos.indexWhere((v) => v.bvid == targetBvid);
        if (resolvedIndex >= 0) {
          playAt(resolvedIndex, resetIdle: false);
        }
      }
    });
  }

  void cancelHoverPlay() {
    _hoverPlayTimer?.cancel();
    _hoverPlayTimer = null;
  }

  void enterPurePlayback() {
    _idleTimer?.cancel();
    cancelHoverPlay();
    state = state.copyWith(
      isPurePlayback: true,
      showControls: false,
    );
    ref.read(topBarDisplayModeProvider.notifier).hide();
  }

  void exitPurePlayback() {
    state = state.copyWith(
      isPurePlayback: false,
      showControls: false,
    );
    if (_currentIndex > 0) {
      ref.read(topBarDisplayModeProvider.notifier).hide();
    } else {
      ref.read(topBarDisplayModeProvider.notifier).showFull();
    }
    resetIdleTimer();
  }

  void toggleControls() {
    if (state.showControls) {
      closeControls();
    } else {
      openControls();
    }
  }

  void openControls() {
    _idleTimer?.cancel();
    cancelHoverPlay();
    // 呼出悬浮控制层即收起左侧热门导轨并进入纯享播放态（已隐藏不回弹原则）
    state = state.copyWith(isPurePlayback: true, showControls: true);
    ref.read(topBarDisplayModeProvider.notifier).hide();
  }

  void closeControls() {
    state = state.copyWith(showControls: false);
  }

  Future<void> playVideo(
    VideoItemModel targetVideo, {
    Duration startPosition = Duration.zero,
    bool resetIdle = true,
  }) async {
    final token = ++_currentPlayToken;

    // [SPEC-002 & SPEC-007 幂等保护] 如果该视频已经正在播放或加载中，直接保持返回
    if (state.currentVideo?.bvid == targetVideo.bvid &&
        (state.isPlaying || state.isLoading)) {
      if (resetIdle) resetIdleTimer();
      return;
    }

    // [SPEC-006] 换台第 0 毫秒即时展示目标视频封面并挂起当前播放流，彻底消除换台黑屏与旧帧残影
    ref.read(globalPlayerManagerProvider.notifier).prepareForSwitch(
      ownerId: 'popular',
      coverUrl: targetVideo.pic,
    );

    state = state.copyWith(
      currentVideo: targetVideo,
      isLoading: true,
      error: null,
    );

    if (resetIdle) {
      resetIdleTimer();
    }

    try {
      int cid = targetVideo.cid;
      VideoItemModel actualVideo = targetVideo;

      if (cid <= 0 && targetVideo.bvid.isNotEmpty) {
        final detail =
            await _playerRepository.fetchFullVideoDetail(targetVideo.bvid);
        if (_isDisposed || token != _currentPlayToken) return;
        cid = detail.cid;
        actualVideo = targetVideo.copyWith(
          cid: cid,
          title: detail.title.isNotEmpty ? detail.title : targetVideo.title,
          owner: detail.owner ?? targetVideo.owner,
          stat: detail.stat ?? targetVideo.stat,
          duration: detail.durationSeconds > 0
              ? detail.durationSeconds
              : targetVideo.duration,
        );
      }

      if (_isDisposed || token != _currentPlayToken) return;

      final preferredQn = _storageService.preferredQuality;
      final playInfo = await _playerRepository.fetchPlayUrl(
        bvid: actualVideo.bvid,
        cid: cid,
        qn: preferredQn,
      );
      if (_isDisposed || token != _currentPlayToken) return;

      state = state.copyWith(
        currentVideo: actualVideo,
        currentPlayUrl: playInfo.playUrl,
        currentAudioUrl: playInfo.audioUrl,
        currentQn: playInfo.currentQn,
        qualities: playInfo.qualities,
      );

      await _setupController(
        playInfo.playUrl,
        audioUrl: playInfo.audioUrl,
        videoFallbackUrls: playInfo.videoFallbackUrls,
        audioFallbackUrls: playInfo.audioFallbackUrls,
        targetQn: playInfo.currentQn,
        startPosition: startPosition,
        videoWidth: playInfo.width,
        videoHeight: playInfo.height,
      );
    } catch (e) {
      if (_isDisposed || token != _currentPlayToken) return;
      debugPrint('[PopularPlayer] 播放热门视频失败: $e');
      state = state.copyWith(
        isLoading: false,
        error: '视频加载失败: $e',
      );
    }
  }

  Future<void> playAt(
    int index, {
    Duration startPosition = Duration.zero,
    bool resetIdle = true,
  }) async {
    final videos = ref.read(popularFeedProvider).videos;
    if (index < 0 || index >= videos.length) return;
    _queueMode = TvPlaybackQueueMode.feedList;

    // [SPEC-002 & SPEC-007 幂等保护] 如果请求播放的正是当前播放中或加载中的项，直接保持，绝不重新拉流
    if (state.currentVideo?.bvid == videos[index].bvid &&
        (state.isPlaying || state.isLoading)) {
      if (resetIdle) resetIdleTimer();
      return;
    }

    if (index >= videos.length - 4) {
      ref.read(popularFeedProvider.notifier).loadMore();
    }

    await playVideo(
      videos[index],
      startPosition: startPosition,
      resetIdle: resetIdle,
    );
  }

  Future<void> playPrevious() async {
    final videos = ref.read(popularFeedProvider).videos;
    final prevIdx = RailVideoBinding.previousIndex(
      videos,
      activeVideo: state.currentVideo,
      currentIndex: _currentIndex,
    );
    if (prevIdx != null) {
      await playAt(prevIdx);
    }
  }

  Future<void> playNext() async {
    final videos = ref.read(popularFeedProvider).videos;
    final nextIdx = RailVideoBinding.nextIndex(
      videos,
      activeVideo: state.currentVideo,
      currentIndex: _currentIndex,
    );
    if (nextIdx != null) {
      await playAt(nextIdx);
    } else {
      await ref.read(popularFeedProvider.notifier).loadMore();
      final updatedVideos = ref.read(popularFeedProvider).videos;
      final loadedNextIdx = RailVideoBinding.nextIndex(
        updatedVideos,
        activeVideo: state.currentVideo,
        currentIndex: _currentIndex,
      );
      if (loadedNextIdx != null) {
        await playAt(loadedNextIdx);
      }
    }
  }

  Future<void> _setupController(
    String videoUrl, {
    String audioUrl = '',
    List<String> videoFallbackUrls = const <String>[],
    List<String> audioFallbackUrls = const <String>[],
    int targetQn = 80,
    Duration startPosition = Duration.zero,
    int videoWidth = 0,
    int videoHeight = 0,
  }) async {
    if (_isDisposed) return;

    _cancelSubscriptions();
    _heartbeatTimer?.cancel();

    final globalManager = _kernel;

    final derivedIdx = _currentIndex;
    final session = PlaybackSession(
      sessionId: 'popular_${state.currentVideo?.bvid ?? ""}',
      ownerId: _ownerId,
      playlist: ref.read(popularFeedProvider).videos,
      currentIndex: derivedIdx >= 0 ? derivedIdx : 0,
      currentVideo: state.currentVideo,
      videoUrl: videoUrl,
      audioUrl: audioUrl,
      videoFallbackUrls: videoFallbackUrls,
      audioFallbackUrls: audioFallbackUrls,
      coverUrl: state.currentVideo?.pic,
      lastPosition: startPosition,
      quality: targetQn,
      videoWidth: videoWidth,
      videoHeight: videoHeight,
    );

    await globalManager.claimPlayer(
      ownerId: _ownerId,
      session: session,
      autoPlay: true,
    );

    bool isWaitingInitialSeek = startPosition > Duration.zero;

    _posSub = globalManager.positionStreamFor(_ownerId).listen((pos) {
      if (!_isDisposed && ref.mounted) {
        if (isWaitingInitialSeek) {
          if (pos == Duration.zero) return;
          isWaitingInitialSeek = false;
        }
        // 当控制栏未展开时按 1Hz 节流更新，彻底终结每秒 60 次全屏 Widget 树重绘风暴
        if (!state.showControls) {
          if (pos.inSeconds != state.position.inSeconds) {
            state = state.copyWith(position: pos);
          }
        } else {
          state = state.copyWith(position: pos);
        }
      }
    });

    _durSub = globalManager.durationStreamFor(_ownerId).listen((dur) {
      if (!_isDisposed && ref.mounted && dur > Duration.zero) {
        state = state.copyWith(duration: dur);
      }
    });

    _playingSub = globalManager.playingStreamFor(_ownerId).listen((isPlaying) {
      if (!_isDisposed && ref.mounted) {
        state = state.copyWith(isPlaying: isPlaying);
      }
    });

    _bufferingSub =
        globalManager.bufferingStreamFor(_ownerId).listen((isBuffering) {
      if (!_isDisposed && ref.mounted) {
        state = state.copyWith(isBuffering: isBuffering);
      }
    });

    _completedSub =
        globalManager.completedStreamFor(_ownerId).listen((completed) {
      if (!_isDisposed && ref.mounted && completed) {
        _handlePlaybackCompleted();
      }
    });

    _errorSub = globalManager.errorStreamFor(_ownerId).listen((err) {
      debugPrint('[PopularPlayer] MediaKit 错误: $err');
    });

    if (state.speed != 1.0) {
      await globalManager.setRateFor(_ownerId, state.speed);
    }

    if (!_isDisposed && ref.mounted) {
      state = state.copyWith(
        isLoading: false,
        isPlaying: true,
        currentQn: targetQn,
        error: null,
      );
      reportHistoryHeartbeat();
      _heartbeatTimer = Timer.periodic(const Duration(seconds: 15), (_) {
        reportHistoryHeartbeat();
      });
    }
  }

  void togglePlay() {
    _kernel.togglePlayFor(_ownerId);
  }

  void seekTo(Duration target) {
    _kernel.seekToFor(_ownerId, target);
  }

  /// 用户主动点击合集选集时切入「合集顺序状态」
  Future<void> playCollectionEpisode(VideoItemModel episode) async {
    _queueMode = TvPlaybackQueueMode.collection;
    await playVideo(episode);
    enterPurePlayback();
  }

  void _handlePlaybackCompleted() {
    final currentBvid = state.currentVideo?.bvid ?? '';
    final companion = currentBvid.isNotEmpty
        ? ref.read(ugcVideoCompanionProvider(currentBvid))
        : null;
    final action = TvPlaybackQueueResolver.resolveNextOnCompleted(
      playMode: switch (state.playMode) {
        TvPlayMode.sequence => TvUgcPlayMode.sequential,
        TvPlayMode.loopSingle => TvUgcPlayMode.singleLoop,
        TvPlayMode.pauseAtEnd => TvUgcPlayMode.pauseAtEnd,
      },
      queueMode: _queueMode,
      currentBvid: currentBvid,
      currentFeedIndex: _currentIndex,
      feedLength: ref.read(popularFeedProvider).videos.length,
      hasMoreFeed: ref.read(popularFeedProvider).videos.isNotEmpty,
      ugcSeason: state.ugcSeason ?? companion?.ugcSeason,
      relatedVideos: state.relatedVideos.isNotEmpty
          ? state.relatedVideos
          : (companion?.relatedVideos ?? const []),
      playedBvids: TvPlaybackSessionHistory.playedSet,
    );
    switch (action) {
      case TvPlaybackNextLoopCurrent():
        seekTo(Duration.zero);
        _kernel.playFor(_ownerId);
      case TvPlaybackNextFeedIndex(:final feedIndex):
        playAt(feedIndex);
      case TvPlaybackNextLoadMoreFeed():
        playNext();
      case TvPlaybackNextVideo(:final video, :final fromCollection):
        if (!fromCollection) {
          _queueMode = TvPlaybackQueueMode.singleRelated;
        }
        playVideo(video);
      case TvPlaybackNextPart():
        playNext();
      case TvPlaybackNextNone():
        if (state.playMode != TvPlayMode.pauseAtEnd) {
          playNext();
        }
    }
  }

  void seekForward({int seconds = 10}) {
    seekTo(state.position + Duration(seconds: seconds));
  }

  void seekBackward({int seconds = 10}) {
    final target = state.position - Duration(seconds: seconds);
    seekTo(target < Duration.zero ? Duration.zero : target);
  }

  Future<void> changeSpeed(double speed) async {
    state = state.copyWith(speed: speed);
    await _kernel.setRateFor(_ownerId, speed);
  }

  void setPlayMode(TvPlayMode mode) {
    state = state.copyWith(playMode: mode);
  }

  Future<void> changeQuality(int targetQn) async {
    final video = state.currentVideo;
    if (video == null || video.bvid.isEmpty || video.cid <= 0) return;
    if (targetQn == state.currentQn) return;
    final resumePos = state.position;
    state = state.copyWith(isLoading: true, error: null);
    try {
      final playInfo = await _playerRepository.fetchPlayUrl(
        bvid: video.bvid,
        cid: video.cid,
        qn: targetQn,
      );
      if (_isDisposed) return;
      await _storageService.setPreferredQuality(playInfo.currentQn);
      state = state.copyWith(
        currentPlayUrl: playInfo.playUrl,
        currentAudioUrl: playInfo.audioUrl,
        currentQn: playInfo.currentQn,
        qualities: playInfo.qualities,
      );
      await _setupController(
        playInfo.playUrl,
        audioUrl: playInfo.audioUrl,
        videoFallbackUrls: playInfo.videoFallbackUrls,
        audioFallbackUrls: playInfo.audioFallbackUrls,
        targetQn: playInfo.currentQn,
        startPosition: resumePos,
        videoWidth: playInfo.width,
        videoHeight: playInfo.height,
      );
    } catch (e) {
      if (_isDisposed) return;
      state = state.copyWith(isLoading: false, error: '切换画质失败: $e');
    }
  }
}

final popularPlayerProvider =
    NotifierProvider<PopularPlayerNotifier, RecommendPlayerState>(
  PopularPlayerNotifier.new,
);

/// 热门流当前播放项的只读派生索引（唯一真相：popularFeedProvider.videos + popularPlayerProvider.currentVideo）
final popularCurrentIndexProvider = Provider<int>((ref) {
  final videos = ref.watch(popularFeedProvider).videos;
  final currentVideo =
      ref.watch(popularPlayerProvider.select((s) => s.currentVideo));
  return RailVideoBinding.resolveIndex(videos, currentVideo);
});
