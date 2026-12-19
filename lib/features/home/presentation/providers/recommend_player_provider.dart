import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/danmaku/danmaku_settings_provider.dart';
import '../../../../core/player/global_player_manager.dart';
import '../../../../core/player/playback_session.dart';
import '../../../../core/player/rail_video_binding.dart';
import '../../../../core/storage/storage_service.dart';
import '../../../../models/video/video_item_model.dart';
import '../../../main/presentation/providers/nav_rail_focus_provider.dart';
import '../../../player/data/repositories/player_repository.dart';
import '../../../player/presentation/ugc/tv_playback_queue.dart';
import '../../../player/presentation/ugc/tv_ugc_player_contract.dart';
import '../../../player/presentation/ugc/ugc_video_companion_provider.dart';
import 'home_provider.dart';
import 'recommend_player_state.dart';

/// TV 推荐流全屏背景播放器状态机
class RecommendPlayerNotifier extends Notifier<RecommendPlayerState> {
  static const String _ownerId = 'recommend';

  Timer? _idleTimer;
  Timer? _hoverPlayTimer;
  Timer? _heartbeatTimer;
  bool _isDisposed = false;
  bool _hasStartedInitialVideo = false;
  int _currentPlayToken = 0;
  TvPlaybackQueueMode _queueMode = TvPlaybackQueueMode.feedList;

  TvPlaybackQueueMode get queueMode => _queueMode;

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
        ref.read(homeFeedProvider).videos,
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

    // 监听首页推荐数据流：一旦推荐数据就绪，默认起播第 1 个视频（索引由 recommendCurrentIndexProvider 被动派生）
    ref.listen(homeFeedProvider, (prev, next) {
      if (!_hasStartedInitialVideo && next.videos.isNotEmpty) {
        _hasStartedInitialVideo = true;
        Future.microtask(() => playAt(0));
      }
    });

    // 检查初始是否已有视频
    final initialVideos = ref.read(homeFeedProvider).videos;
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

  /// 外部主动显式调用停止并销毁播放器
  void disposePlayer() {
    _stopAndDispose();
  }

  /// 瞬间静音并暂停，专用于退出路由触发的第 0 毫秒切断音频与截取冻结快照
  void pauseAndStopAudio() {
    if (_isDisposed) return;
    if (ref.mounted) {
      state = state.copyWith(isPlaying: false, isLoading: false);
    }
    try {
      if (ref.mounted) {
        ref
            .read(globalPlayerManagerProvider.notifier)
            .releasePlayer('recommend');
      }
    } catch (e) {
      debugPrint('[RecommendPlayer] 释放播放器异常: $e');
    }
  }

  /// [SPEC-003 & SPEC-008] 从其他 Tab 切回推荐页时恢复播放（原点断点自愈续播）
  Future<void> resumePlayback() async {
    if (_isDisposed) return;
    if (state.isPlaying || state.isLoading) {
      return;
    }
    final globalManager = ref.read(globalPlayerManagerProvider.notifier);

    // 1. 若全局播放器中当前活跃会话正是推荐页且流地址一致，直接原点继续播放，绝不重新拉流或重置流
    if (globalManager.state.activeOwnerId == 'recommend' &&
        globalManager.state.activeSession?.videoUrl == state.currentPlayUrl &&
        state.currentPlayUrl.isNotEmpty) {
      await globalManager.play();
      return;
    }

    // 2. 优先从全局缓存的历史会话恢复 (含上次断点进度与流地址)
    final cached = globalManager.getCachedSession('recommend');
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
    final videos = ref.read(homeFeedProvider).videos;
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
      debugPrint('[RecommendPlayer] 暂停捕获会话异常: $e');
    }
  }

  /// 向 B 站官方上报播放心跳进度，确保观看记录进入云端历史
  void reportHistoryHeartbeat() {
    if (_isDisposed) return;
    try {
      final videos = ref.read(homeFeedProvider).videos;
      final cur = state.currentVideo ?? videos.firstOrNull;
      if (cur != null && cur.bvid.isNotEmpty && cur.cid > 0) {
        final playedSec = currentPosition.inSeconds;
        _playerRepository.reportHeartbeat(
          bvid: cur.bvid,
          cid: cur.cid,
          playedTime: playedSec,
          duration: state.duration.inSeconds,
        );
      }
    } catch (e) {
      debugPrint('[RecommendPlayer] 心跳上报异常: $e');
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

  /// 重置 5 秒无操作定时器（在左侧卡片未隐藏时，任何按键操作均重置该计时）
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

  /// 规划 3 秒停留自动切换视频（若用户在当前卡片停留满 3 秒无操作，自动切播该视频）
  void scheduleHoverPlay(int index) {
    _hoverPlayTimer?.cancel();
    if (index < 0 || index == _currentIndex) return;

    _hoverPlayTimer = Timer(const Duration(seconds: 3), () {
      if (!_isDisposed && ref.mounted) {
        final videos = ref.read(homeFeedProvider).videos;
        if (index < videos.length) {
          // 停留触发的自动切播不重置 5 秒隐藏倒计时
          playAt(index, resetIdle: false);
        }
      }
    });
  }

  /// 取消停留切换倒计时（例如用户按下了 OK 立即起播，或焦点移出了卡片列表）
  void cancelHoverPlay() {
    _hoverPlayTimer?.cancel();
    _hoverPlayTimer = null;
  }

  /// 进入纯享播放模式（左侧卡片与顶栏全部淡出隐藏）
  void enterPurePlayback() {
    _idleTimer?.cancel();
    cancelHoverPlay();
    state = state.copyWith(
      isPurePlayback: true,
      showControls: false,
    );
    ref.read(topBarDisplayModeProvider.notifier).hide();
  }

  /// 退出纯享播放模式（重新唤出左侧推荐列表与顶部栏）
  void exitPurePlayback() {
    state = state.copyWith(
      isPurePlayback: false,
      showControls: false,
    );
    if (_currentIndex > 0) {
      ref.read(topBarDisplayModeProvider.notifier).showCompact();
    } else {
      ref.read(topBarDisplayModeProvider.notifier).showFull();
    }
    resetIdleTimer();
  }

  /// 切换播放器控制浮层显隐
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
    // 呼出悬浮控制层即视为收起左侧视频栏并进入纯享播放态，
    // 之后隐藏控制层必须留在纯享播放，不得把已隐藏的视频栏重新弹回。
    state = state.copyWith(isPurePlayback: true, showControls: true);
    ref.read(topBarDisplayModeProvider.notifier).hide();
  }

  void closeControls() {
    state = state.copyWith(showControls: false);
  }

  /// 标记冷启动卡片0自动落焦已完成
  void markColdBootFocusCompleted() {
    if (!state.hasCompletedColdBootFocus) {
      state = state.copyWith(hasCompletedColdBootFocus: true);
    }
  }

  /// 播放指定视频对象 (支持来自推荐流、合集、UP主作品或相关推荐)
  Future<void> playVideo(
    VideoItemModel targetVideo, {
    Duration startPosition = Duration.zero,
    bool resetIdle = true,
  }) async {
    final token = ++_currentPlayToken;
    TvPlaybackSessionHistory.recordPlayed(targetVideo.bvid);

    // [SPEC-002 & SPEC-007 幂等保护] 如果该视频已经正在播放或加载中，直接保持返回
    if (state.currentVideo?.bvid == targetVideo.bvid &&
        (state.isPlaying || state.isLoading)) {
      if (resetIdle) resetIdleTimer();
      return;
    }

    // [SPEC-006] 换台第 0 毫秒即时展示目标视频封面并挂起当前播放流，彻底消除换台黑屏与旧帧残影
    ref.read(globalPlayerManagerProvider.notifier).prepareForSwitch(
      ownerId: 'recommend',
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

      // 若未携带有效 cid，异步从详情接口拉取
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
      if (_isDisposed || token != _currentPlayToken) return;

      // 并行异步加载额外数据（在线人数、合集、UP主作品、相关推荐、点赞状态）
      _loadExtraDetails(actualVideo);
    } catch (e) {
      if (_isDisposed || token != _currentPlayToken) return;
      debugPrint('[RecommendPlayer] 播放视频失败: $e');
      state = state.copyWith(
        isLoading: false,
        error: '视频加载失败: $e',
      );
    }
  }

  /// 播放指定 BVID 的视频
  Future<void> playBvid(
    String bvid, {
    int cid = 0,
    Duration startPosition = Duration.zero,
  }) async {
    final video = VideoItemModel(
      bvid: bvid,
      cid: cid,
      title: '加载中...',
    );
    await playVideo(video, startPosition: startPosition);
  }

  /// 播放指定索引的推荐视频
  Future<void> playAt(
    int index, {
    Duration startPosition = Duration.zero,
    bool resetIdle = true,
  }) async {
    final videos = ref.read(homeFeedProvider).videos;
    if (index < 0 || index >= videos.length) return;
    _queueMode = TvPlaybackQueueMode.feedList;

    // [SPEC-002 & SPEC-007 幂等保护] 如果请求播放的正是当前播放中或加载中的项，直接保持，绝不重新拉流
    if (state.currentVideo?.bvid == videos[index].bvid &&
        (state.isPlaying || state.isLoading)) {
      if (resetIdle) resetIdleTimer();
      return;
    }

    // 预加载下一页
    if (index >= videos.length - 4) {
      ref.read(homeFeedProvider.notifier).loadMore();
    }

    await playVideo(
      videos[index],
      startPosition: startPosition,
      resetIdle: resetIdle,
    );
  }

  /// 即时上下键切台：上一个视频（在纯享模式下保持纯享）
  Future<void> playPrevious() async {
    final videos = ref.read(homeFeedProvider).videos;
    final prevIdx = RailVideoBinding.previousIndex(
      videos,
      activeVideo: state.currentVideo,
      currentIndex: _currentIndex,
    );
    if (prevIdx != null) {
      await playAt(prevIdx);
    }
  }

  /// 即时上下键切台：下一个视频（在纯享模式下保持纯享）
  Future<void> playNext() async {
    final videos = ref.read(homeFeedProvider).videos;
    final curIdx = _currentIndex;
    final nextIdx = RailVideoBinding.nextIndex(
      videos,
      activeVideo: state.currentVideo,
      currentIndex: curIdx,
    );
    if (nextIdx != null) {
      await playAt(nextIdx);
    } else {
      await ref.read(homeFeedProvider.notifier).loadMore();
      final updatedVideos = ref.read(homeFeedProvider).videos;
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

  /// 异步并行加载当前视频的合集、UP主作品、相关推荐与点赞
  void _loadExtraDetails(VideoItemModel video) {
    // 1. 在线人数
    _playerRepository
        .fetchOnlineTotal(bvid: video.bvid, cid: video.cid)
        .then((total) {
      if (!_isDisposed && ref.mounted) {
        state = state.copyWith(onlineCount: total);
      }
    }).catchError((_) {});

    // 2. 点赞状态
    _playerRepository.fetchHasLike(video.bvid).then((hasLike) {
      if (!_isDisposed && ref.mounted) {
        state = state.copyWith(hasLike: hasLike);
      }
    }).catchError((_) {});

    // 3. 完整详情（包括 ugc_season 合集）
    _playerRepository.fetchFullVideoDetail(video.bvid).then((detail) {
      if (!_isDisposed && ref.mounted) {
        state = state.copyWith(
          ugcSeason: detail.ugcSeason,
        );
        // 4. UP主作品 (根据 owner.mid)
        if (detail.owner != null && detail.owner!.mid > 0) {
          _playerRepository
              .fetchUpWorks(mid: detail.owner!.mid)
              .then((upWorks) {
            if (!_isDisposed && ref.mounted) {
              state = state.copyWith(upWorks: upWorks);
            }
          }).catchError((_) {});
        }
      }
    }).catchError((_) {});

    // 5. 相关推荐
    _playerRepository.fetchRelatedVideos(video.bvid).then((related) {
      if (!_isDisposed && ref.mounted) {
        state = state.copyWith(relatedVideos: related);
      }
    }).catchError((_) {});
  }

  /// 初始化/激活全局单例 Player 引擎与会话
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
      sessionId: 'recommend_${state.currentVideo?.bvid ?? ""}',
      ownerId: _ownerId,
      playlist: ref.read(homeFeedProvider).videos,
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
        _onPlaybackCompleted();
      }
    });

    _errorSub = globalManager.errorStreamFor(_ownerId).listen((err) {
      debugPrint('[RecommendPlayer] MediaKit 错误: $err');
    });

    // 设置播放速率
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

  /// 用户主动点击合集选集时切入「合集顺序状态」，后续播完按合集顺序自动衔接
  Future<void> playCollectionEpisode(VideoItemModel episode) async {
    _queueMode = TvPlaybackQueueMode.collection;
    await playVideo(episode);
    enterPurePlayback();
  }

  void _onPlaybackCompleted() {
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
      feedLength: ref.read(homeFeedProvider).videos.length,
      hasMoreFeed: ref.read(homeFeedProvider).hasMore,
      ugcSeason: state.ugcSeason ?? companion?.ugcSeason,
      relatedVideos: state.relatedVideos.isNotEmpty
          ? state.relatedVideos
          : (companion?.relatedVideos ?? const []),
      playedBvids: TvPlaybackSessionHistory.playedSet,
    );
    switch (action) {
      case TvPlaybackNextLoopCurrent():
        _kernel.seekToFor(_ownerId, Duration.zero);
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

  /// 播放 / 暂停切换
  void togglePlay() {
    _kernel.togglePlayFor(_ownerId);
  }

  /// 进度跳转 (Seek)
  void seekTo(Duration target) {
    _kernel.seekToFor(_ownerId, target);
  }

  void seekForward({int seconds = 10}) {
    seekTo(currentPosition + Duration(seconds: seconds));
  }

  void seekBackward({int seconds = 10}) {
    seekTo(currentPosition - Duration(seconds: seconds));
  }

  /// 切换清晰度 (记忆续播)
  Future<void> changeQuality(int targetQn) async {
    if (targetQn == state.currentQn) return;

    final curVideo = state.currentVideo;
    if (curVideo == null) return;

    final currentPos = currentPosition;
    state = state.copyWith(isLoading: true);

    try {
      final playInfo = await _playerRepository.fetchPlayUrl(
        bvid: curVideo.bvid,
        cid: curVideo.cid,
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
        startPosition: currentPos,
        videoWidth: playInfo.width,
        videoHeight: playInfo.height,
      );
    } catch (e) {
      if (_isDisposed) return;
      state = state.copyWith(
        isLoading: false,
        error: '清晰度切换失败: $e',
      );
    }
  }

  /// 切换倍速
  Future<void> changeSpeed(double speed) async {
    state = state.copyWith(speed: speed);
    try {
      await _kernel.setRateFor(_ownerId, speed);
    } catch (e) {
      debugPrint('[RecommendPlayer] 设置播放倍速异常: $e');
    }
  }

  /// 切换播放模式 (顺序连播 vs 单集循环)
  void setPlayMode(TvPlayMode mode) {
    state = state.copyWith(playMode: mode);
  }

  /// 弹幕开关与参数调节（同步持久化至全局 danmakuSettingsProvider）
  void toggleDanmaku() {
    final next = !state.danmakuEnabled;
    state = state.copyWith(danmakuEnabled: next);
    ref.read(danmakuSettingsProvider.notifier).setEnabled(next);
  }

  void setDanmakuSize(double size) {
    state = state.copyWith(danmakuSize: size);
    ref.read(danmakuSettingsProvider.notifier).setFontSizeScale(size);
  }

  void setDanmakuSpeed(double speed) {
    state = state.copyWith(danmakuSpeed: speed);
    ref.read(danmakuSettingsProvider.notifier).setSpeedScale(speed);
  }

  void setDanmakuArea(double area) {
    state = state.copyWith(danmakuArea: area);
    ref.read(danmakuSettingsProvider.notifier).setDisplayArea(area);
  }

  /// 点赞操作
  Future<void> toggleLike() async {
    final bvid = state.currentVideo?.bvid ?? '';
    if (bvid.isEmpty) return;

    final prev = state.hasLike;
    final success = await _playerRepository.toggleLike(
      bvid: bvid,
      currentLiked: prev,
    );
    if (success && !_isDisposed && ref.mounted) {
      state = state.copyWith(hasLike: !prev, hasDislike: false);
    }
  }

  /// 点踩操作
  void toggleDislike() {
    state = state.copyWith(
      hasDislike: !state.hasDislike,
      hasLike: false,
    );
  }

  /// 投币操作
  Future<bool> addCoin({int multiply = 1}) async {
    final bvid = state.currentVideo?.bvid ?? '';
    if (bvid.isEmpty) return false;

    final success = await _playerRepository.addCoin(
      bvid: bvid,
      multiply: multiply,
    );
    if (success && !_isDisposed && ref.mounted) {
      state = state.copyWith(hasCoin: true);
    }
    return success;
  }

  /// 收藏操作
  void toggleFavorite() {
    state = state.copyWith(hasFav: !state.hasFav);
  }

  /// 一键三连 (长按蓄力满触发)
  Future<bool> doTriple() async {
    final bvid = state.currentVideo?.bvid ?? '';
    if (bvid.isEmpty) return false;

    final success = await _playerRepository.doTriple(bvid);
    if (success && !_isDisposed && ref.mounted) {
      state = state.copyWith(
        hasLike: true,
        hasCoin: true,
        hasFav: true,
      );
    }
    return success;
  }
}

/// Recommend Player Provider
final recommendPlayerProvider =
    NotifierProvider<RecommendPlayerNotifier, RecommendPlayerState>(
  RecommendPlayerNotifier.new,
);

/// 推荐流当前播放项的只读派生索引（唯一真相：homeFeedProvider.videos + recommendPlayerProvider.currentVideo）
final recommendCurrentIndexProvider = Provider<int>((ref) {
  final videos = ref.watch(homeFeedProvider).videos;
  final currentVideo =
      ref.watch(recommendPlayerProvider.select((s) => s.currentVideo));
  return RailVideoBinding.resolveIndex(videos, currentVideo);
});
