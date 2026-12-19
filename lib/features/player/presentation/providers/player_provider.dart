import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/player/global_player_manager.dart';
import '../../../../core/services/display_capability_service.dart';
import '../../../../core/storage/storage_service.dart';
import '../../../../models/video/video_part_model.dart';
import '../../data/repositories/player_repository.dart';
import '../../../../models/video/video_item_model.dart';
import '../ugc/tv_playback_queue.dart';
import '../ugc/tv_ugc_player_contract.dart';
import '../ugc/ugc_video_companion_provider.dart';
import 'player_state.dart';

/// TV 播放器控制器与状态管理 (绑定全局唯一播放器内核，自身记录独立播放状态)
class PlayerNotifier extends Notifier<PlayerState> {
  final String bvid;
  Timer? _hideControlsTimer;
  Timer? _saveHistoryTimer;
  Timer? _heartbeatTimer;

  bool _isDisposed = false;

  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<bool>? _bufferingSub;
  StreamSubscription<String>? _errorSub;
  StreamSubscription<bool>? _completedSub;

  TvUgcPlayMode _playMode = TvUgcPlayMode.sequential;
  int _currentCdnIndex = 0;

  /// 当合集播到下一集或单稿件自动续播相关推荐时，通知宿主原地切流
  ValueChanged<VideoItemModel>? onAutoPlayNextVideo;

  TvUgcPlayMode get playMode => _playMode;
  int get currentCdnIndex => _currentCdnIndex;

  void setPlayMode(TvUgcPlayMode mode) {
    _playMode = mode;
  }

  /// 切换当前视频 CDN 线路并保留当前播放进度
  Future<void> selectCdnLine(int index) async {
    if (_isDisposed) return;
    final candidates = <String>[
      if (state.currentUrl.isNotEmpty) state.currentUrl,
      ...state.videoFallbackUrls,
    ];
    if (index < 0 || index >= candidates.length) return;
    _currentCdnIndex = index;
    final primaryUrl = candidates[index];
    final fallbacks = <String>[
      for (var i = 0; i < candidates.length; i++)
        if (i != index) candidates[i],
    ];
    final resumePos = currentPosition;
    await _setupController(
      primaryUrl,
      audioUrl: state.currentAudioUrl,
      videoFallbackUrls: fallbacks,
      audioFallbackUrls: state.audioFallbackUrls,
      startPosition: resumePos,
      targetQn: state.currentQn,
    );
  }

  late final PlayerRepository _repository;
  late final StorageService _storageService;

  PlayerNotifier(this.bvid);

  String get _ownerId => 'player:$bvid';
  GlobalPlayerManager get _kernel =>
      ref.read(globalPlayerManagerProvider.notifier);

  Duration get currentPosition {
    final pos = _kernel.currentPositionFor(_ownerId);
    return pos > Duration.zero ? pos : state.position;
  }

  void pause() => _kernel.pauseFor(_ownerId);

  @override
  PlayerState build() {
    _isDisposed = false;
    _repository = ref.read(playerRepositoryProvider);
    _storageService = ref.read(storageServiceProvider);

    ref.onDispose(() {
      _stopAndDispose();
    });

    // 启动异步加载视频
    TvPlaybackSessionHistory.recordPlayed(bvid);
    Future.microtask(() => _initVideo(bvid));
    return PlayerState(bvid: bvid);
  }

  void _cancelSubscriptions() {
    _posSub?.cancel();
    _durSub?.cancel();
    _playingSub?.cancel();
    _bufferingSub?.cancel();
    _errorSub?.cancel();
    _completedSub?.cancel();
  }

  /// 播放完毕后按统一队列状态机自动衔接（单集循环 → 合集/分P 下一集 → 相关推荐首条未播视频）
  void _handlePlaybackCompleted() {
    if (_isDisposed || !ref.mounted) return;
    final companion = ref.read(ugcVideoCompanionProvider(bvid));
    final effectiveParts = state.parts.isNotEmpty
        ? state.parts
        : companion.parts;
    final hasCollection =
        (companion.ugcSeason != null && companion.ugcSeason!.items.isNotEmpty) ||
        effectiveParts.length > 1;
    final queueMode = TvPlaybackQueueResolver.resolveInitialMode(
      hasFeedList: false,
      hasCollection: hasCollection,
    );
    final action = TvPlaybackQueueResolver.resolveNextOnCompleted(
      playMode: _playMode,
      queueMode: queueMode,
      currentBvid: bvid,
      parts: effectiveParts,
      currentPartIndex: state.currentPartIndex,
      ugcSeason: companion.ugcSeason,
      relatedVideos: companion.relatedVideos,
      playedBvids: TvPlaybackSessionHistory.playedSet,
    );
    switch (action) {
      case TvPlaybackNextLoopCurrent():
        _kernel.seekToFor(_ownerId, Duration.zero);
        _kernel.playFor(_ownerId);
      case TvPlaybackNextPart(:final partIndex):
        changePart(partIndex);
      case TvPlaybackNextVideo(:final video):
        onAutoPlayNextVideo?.call(video);
      case TvPlaybackNextFeedIndex():
      case TvPlaybackNextLoadMoreFeed():
      case TvPlaybackNextNone():
        break;
    }
  }

  /// 外部主动显式调用停止并销毁播放器
  void disposePlayer() {
    _stopAndDispose();
  }

  /// 瞬间静音并暂停，专用于退出路由触发的第 0 毫秒切断音频
  void pauseAndStopAudio() {
    if (_isDisposed) return;
    _kernel.stopAudioFor(_ownerId);
  }

  /// 停止音频与视频输出并释放全局内核绑定，彻底消除退出界面后声音还在继续的竞态问题
  void _stopAndDispose() {
    if (_isDisposed) return;
    saveCurrentProgress();
    reportHistoryHeartbeat();

    _isDisposed = true;

    _hideControlsTimer?.cancel();
    _saveHistoryTimer?.cancel();
    _heartbeatTimer?.cancel();
    _cancelSubscriptions();

    Future.microtask(() {
      try {
        if (ref.mounted) {
          _kernel.unbindOwner(_ownerId);
        }
      } catch (e) {
        debugPrint('[PlayerNotifier] 销毁解绑内核异常: $e');
      }
    });
  }

  /// 保存当前视频播放进度
  void saveCurrentProgress() {
    if (_isDisposed) return;
    try {
      final pos = currentPosition;
      final dur = _kernel.currentDurationFor(_ownerId) > Duration.zero
          ? _kernel.currentDurationFor(_ownerId)
          : state.duration;

      if (pos.inSeconds > 5) {
        if (dur > Duration.zero && (dur.inSeconds - pos.inSeconds) <= 10) {
          // 视频接近尾声（剩余不到 10 秒），重置进度
          _storageService.removeVideoProgress(bvid);
        } else {
          _storageService.saveVideoProgress(bvid, pos.inSeconds);
        }
      }
    } catch (e) {
      debugPrint('[PlayerNotifier] 保存播放进度异常: $e');
    }
  }

  /// 向 B 站官方上报播放心跳进度，确保视频进入云端观看历史
  void reportHistoryHeartbeat() {
    if (_isDisposed) return;
    try {
      if (state.bvid.isNotEmpty && state.cid > 0) {
        final playedSec = currentPosition.inSeconds;
        _repository.reportHeartbeat(
          bvid: state.bvid,
          cid: state.cid,
          playedTime: playedSec,
          duration: state.duration.inSeconds,
        );
      }
    } catch (e) {
      debugPrint('[PlayerNotifier] 心跳上报异常: $e');
    }
  }

  /// 初始化视频流
  Future<void> _initVideo(String bvid) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      // 1. 获取视频详情 (title, cid)
      final detail = await _repository.fetchVideoDetail(bvid);
      if (_isDisposed) return;

      final totalDuration = Duration(seconds: detail.durationSeconds);
      state = state.copyWith(
        title: detail.title,
        cid: detail.cid,
        duration: totalDuration,
      );

      // 2. 读取该视频历史播放记录
      final savedProgressSec = _storageService.getVideoProgress(bvid);
      Duration initialPosition = Duration.zero;
      if (savedProgressSec > 5 &&
          (detail.durationSeconds == 0 ||
              savedProgressSec < detail.durationSeconds - 10)) {
        initialPosition = Duration(seconds: savedProgressSec);
      }

      // 3. 获取播放流 (优先申请用户手动设置的偏好画质，默认 120/4K 超清规格)
      final preferredQn = _storageService.preferredQuality;
      final playInfo = await _repository.fetchPlayUrl(
        bvid: bvid,
        cid: detail.cid,
        qn: preferredQn,
      );
      if (_isDisposed) return;

      state = state.copyWith(
        currentUrl: playInfo.playUrl,
        videoFallbackUrls: playInfo.videoFallbackUrls,
        currentAudioUrl: playInfo.audioUrl,
        audioFallbackUrls: playInfo.audioFallbackUrls,
        currentQn: playInfo.currentQn,
        qualities: playInfo.qualities,
        position: initialPosition,
      );

      // 4. 初始化播放器引擎并从历史进度开始播放
      await _setupController(
        playInfo.playUrl,
        audioUrl: playInfo.audioUrl,
        videoFallbackUrls: playInfo.videoFallbackUrls,
        audioFallbackUrls: playInfo.audioFallbackUrls,
        targetQn: playInfo.currentQn,
        startPosition: initialPosition,
        videoWidth: playInfo.width,
        videoHeight: playInfo.height,
      );

      // 5. 异步并行加载分P选集列表、在线观看人数与点赞状态 (零Mock，真实API)
      _loadExtraVideoData(bvid, detail.cid);
    } catch (e) {
      if (_isDisposed) return;
      debugPrint('[PlayerNotifier] 初始化异常: $e');
      state = state.copyWith(isLoading: false, error: '视频加载失败: $e');
    }
  }

  /// 错误重试加载视频
  Future<void> retry() async {
    await _initVideo(bvid);
  }

  /// 绑定全局唯一播放器内核并原子挂入音视频双轨
  Future<void> _setupController(
    String url, {
    String audioUrl = '',
    List<String> videoFallbackUrls = const <String>[],
    List<String> audioFallbackUrls = const <String>[],
    int targetQn = 120,
    Duration startPosition = Duration.zero,
    int videoWidth = 0,
    int videoHeight = 0,
  }) async {
    if (_isDisposed) return;

    _cancelSubscriptions();
    _saveHistoryTimer?.cancel();

    try {
      final epoch = await _kernel.bindOwner(_ownerId);
      if (_isDisposed) return;

      final bool isHdrQn = targetQn == 125 || targetQn == 126;
      final bool isHdrCapable = ref
          .read(displayCapabilityProvider)
          .isHdrSupported;
      final bool shouldUseHdr = isHdrQn && isHdrCapable;

      bool isWaitingInitialSeek = startPosition > Duration.zero;

      _posSub = _kernel.positionStreamFor(_ownerId).listen((pos) {
        if (!_isDisposed) {
          if (isWaitingInitialSeek) {
            if (pos == Duration.zero) return;
            isWaitingInitialSeek = false;
          }
          state = state.copyWith(position: pos);
        }
      });

      _durSub = _kernel.durationStreamFor(_ownerId).listen((dur) {
        if (!_isDisposed && dur > Duration.zero) {
          state = state.copyWith(duration: dur);
        }
      });

      _playingSub = _kernel.playingStreamFor(_ownerId).listen((playing) {
        if (!_isDisposed) {
          state = state.copyWith(isPlaying: playing);
        }
      });

      _bufferingSub = _kernel.bufferingStreamFor(_ownerId).listen((buffering) {
        if (!_isDisposed) {
          state = state.copyWith(isBuffering: buffering);
        }
      });

      _errorSub = _kernel.errorStreamFor(_ownerId).listen((err) {
        debugPrint('[PlayerNotifier] MediaKit error: $err');
      });

      _completedSub = _kernel.completedStreamFor(_ownerId).listen((completed) {
        if (_isDisposed || !completed) return;
        _handlePlaybackCompleted();
      });

      await _kernel.setVolumeFor(_ownerId, 100.0);
      final mounted = await _kernel.mountMedia(
        ownerId: _ownerId,
        epoch: epoch,
        videoUrl: url,
        audioUrl: audioUrl.isNotEmpty ? audioUrl : null,
        videoFallbackUrls: videoFallbackUrls,
        audioFallbackUrls: audioFallbackUrls,
        startPosition: startPosition,
        autoPlay: true,
        isLive: false,
        useHdr: shouldUseHdr,
        hdrLabel: targetQn == 126 ? '杜比视界 切换中' : 'HDR 切换中',
        videoWidth: videoWidth,
        videoHeight: videoHeight,
        headers: const {
          'Referer': ApiConstants.defaultReferer,
          'User-Agent': ApiConstants.defaultUserAgent,
        },
      );
      if (!mounted || _isDisposed) return;

      if (!_isDisposed) {
        state = state.copyWith(isLoading: false, isPlaying: true, error: null);

        _resetHideControlsTimer();

        _saveHistoryTimer = Timer.periodic(const Duration(seconds: 5), (_) {
          if (!_isDisposed) {
            saveCurrentProgress();
          }
        });

        _heartbeatTimer?.cancel();
        reportHistoryHeartbeat();
        _heartbeatTimer = Timer.periodic(const Duration(seconds: 15), (_) {
          if (!_isDisposed) {
            reportHistoryHeartbeat();
          }
        });
      }
    } catch (e) {
      if (_isDisposed) return;
      debugPrint('[PlayerNotifier] 播放器初始化错误: $e');
      state = state.copyWith(isLoading: false, error: '视频流解析失败，请尝试切换画质或重试: $e');
    }
  }

  /// 切换播放/暂停
  void togglePlay() {
    if (_isDisposed) return;
    _kernel.togglePlayFor(_ownerId);
    showControlsTemporarily();
  }

  /// 遥控器快进
  void seekForward({int seconds = 10}) {
    if (_isDisposed) return;
    final cur = currentPosition;
    final max = _kernel.currentDurationFor(_ownerId) > Duration.zero
        ? _kernel.currentDurationFor(_ownerId)
        : state.duration;
    final target = cur + Duration(seconds: seconds);
    _kernel.seekToFor(
      _ownerId,
      max > Duration.zero && target > max ? max : target,
    );
    showControlsTemporarily();
  }

  /// 遥控器快退
  void seekBackward({int seconds = 10}) {
    if (_isDisposed) return;
    final cur = currentPosition;
    final target = cur - Duration(seconds: seconds);
    _kernel.seekToFor(
      _ownerId,
      target < Duration.zero ? Duration.zero : target,
    );
    showControlsTemporarily();
  }

  /// 精确跳转指定进度 (用于长按连续快进快退松手时一次性提交)
  void seekTo(Duration target) {
    if (_isDisposed) return;
    final max = _kernel.currentDurationFor(_ownerId) > Duration.zero
        ? _kernel.currentDurationFor(_ownerId)
        : state.duration;
    final clamped = target < Duration.zero
        ? Duration.zero
        : (max > Duration.zero && target > max ? max : target);
    _kernel.seekToFor(_ownerId, clamped);
    showControlsTemporarily();
  }

  /// 切换画质 (无缝记忆并接续当前播放进度，绝不从头开始)
  Future<void> changeQuality(int targetQn) async {
    if (targetQn == state.currentQn || state.isLoading || _isDisposed) {
      closeQualityPanel();
      return;
    }

    // 记录切换前精准的播放进度
    final currentPos = currentPosition;
    state = state.copyWith(isLoading: true, showQualityPanel: false);

    try {
      final playInfo = await _repository.fetchPlayUrl(
        bvid: state.bvid,
        cid: state.cid,
        qn: targetQn,
      );
      if (_isDisposed) return;

      // 持久化用户选择的画质偏好，后续打开任何视频优先尝试该画质
      await _storageService.setPreferredQuality(targetQn);

      state = state.copyWith(
        currentUrl: playInfo.playUrl,
        videoFallbackUrls: playInfo.videoFallbackUrls,
        currentAudioUrl: playInfo.audioUrl,
        audioFallbackUrls: playInfo.audioFallbackUrls,
        currentQn: playInfo.currentQn,
        qualities: playInfo.qualities.isNotEmpty
            ? playInfo.qualities
            : state.qualities,
      );

      // 对于 Android TV 平台与 mediacodec_embed 驱动，切换分辨率/编解码器时，
      // 底层 MediaCodec 和 Native Surface 必须完整重建与重绑定，
      // 避免旧 Surface 在分辨率变更时报 ERROR_NO_MEMORY 或 "Could not open codec" 导致黑屏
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
      debugPrint('[PlayerNotifier] 切换画质失败: $e');
      state = state.copyWith(isLoading: false, error: '切换画质失败: $e');
    }
  }

  /// 显示/隐藏控制栏
  void toggleControls() {
    if (_isDisposed) return;
    state = state.copyWith(showControls: !state.showControls);
    if (state.showControls) {
      _resetHideControlsTimer();
    } else {
      _hideControlsTimer?.cancel();
    }
  }

  /// 隐藏控制栏
  void hideControls() {
    if (_isDisposed) return;
    _hideControlsTimer?.cancel();
    state = state.copyWith(showControls: false);
  }

  void showControlsTemporarily() {
    if (_isDisposed) return;
    state = state.copyWith(showControls: true);
    _resetHideControlsTimer();
  }

  void _resetHideControlsTimer() {
    _hideControlsTimer?.cancel();
    _hideControlsTimer = Timer(const Duration(seconds: 5), () {
      if (state.showControls && !state.showQualityPanel && !_isDisposed) {
        state = state.copyWith(showControls: false);
      }
    });
  }

  /// 打开画质选择面板
  void openQualityPanel() {
    if (_isDisposed) return;
    _hideControlsTimer?.cancel();
    state = state.copyWith(showQualityPanel: true, showControls: true);
  }

  /// 关闭画质选择面板
  void closeQualityPanel() {
    if (_isDisposed) return;
    state = state.copyWith(showQualityPanel: false);
    _resetHideControlsTimer();
  }

  /// 异步并行获取附加数据 (分P选集、在线人数、点赞状态)
  Future<void> _loadExtraVideoData(String bvid, int currentCid) async {
    if (_isDisposed || !ref.mounted) return;
    try {
      final partsFuture = _repository.fetchPageList(bvid);
      final onlineFuture = _repository.fetchOnlineTotal(
        bvid: bvid,
        cid: currentCid,
      );
      final likeFuture = _repository.fetchHasLike(bvid);

      final results = await Future.wait([
        partsFuture,
        onlineFuture,
        likeFuture,
      ]);
      if (_isDisposed || !ref.mounted) return;

      final parts = results[0] as List<VideoPartItem>;
      final online = results[1] as String;
      final hasLike = results[2] as bool;

      int partIdx = 0;
      for (int i = 0; i < parts.length; i++) {
        if (parts[i].cid == currentCid) {
          partIdx = i;
          break;
        }
      }

      state = state.copyWith(
        parts: parts,
        currentPartIndex: partIdx,
        onlineCount: online,
        isLiked: hasLike,
      );
    } catch (e) {
      if (!_isDisposed && ref.mounted) {
        debugPrint('[PlayerNotifier] 获取额外数据异常: $e');
      }
    }
  }

  /// 切换分 P 选集
  Future<void> changePart(int index) async {
    if (index < 0 || index >= state.parts.length || _isDisposed) return;
    final targetPart = state.parts[index];
    if (targetPart.cid == state.cid) {
      closePartDrawer();
      return;
    }

    state = state.copyWith(
      isLoading: true,
      cid: targetPart.cid,
      currentPartIndex: index,
      showPartDrawer: false,
    );

    try {
      final preferredQn = _storageService.preferredQuality;
      final playInfo = await _repository.fetchPlayUrl(
        bvid: bvid,
        cid: targetPart.cid,
        qn: preferredQn,
      );
      if (_isDisposed) return;

      state = state.copyWith(
        currentUrl: playInfo.playUrl,
        videoFallbackUrls: playInfo.videoFallbackUrls,
        currentAudioUrl: playInfo.audioUrl,
        audioFallbackUrls: playInfo.audioFallbackUrls,
        currentQn: playInfo.currentQn,
        qualities: playInfo.qualities,
      );

      await _setupController(
        playInfo.playUrl,
        audioUrl: playInfo.audioUrl,
        videoFallbackUrls: playInfo.videoFallbackUrls,
        audioFallbackUrls: playInfo.audioFallbackUrls,
        targetQn: playInfo.currentQn,
        startPosition: Duration.zero,
        videoWidth: playInfo.width,
        videoHeight: playInfo.height,
      );

      // 更新该分 P 的实时在线人数
      final online = await _repository.fetchOnlineTotal(
        bvid: bvid,
        cid: targetPart.cid,
      );
      if (!_isDisposed) {
        state = state.copyWith(onlineCount: online);
      }
    } catch (e) {
      if (_isDisposed) return;
      state = state.copyWith(isLoading: false, error: '切换分P失败: $e');
    }
  }

  /// 切换点赞状态
  Future<void> toggleLike() async {
    final current = state.isLiked;
    final ok = await _repository.toggleLike(bvid: bvid, currentLiked: current);
    if (ok && !_isDisposed) {
      state = state.copyWith(isLiked: !current);
    }
  }

  /// 一键三连 (点赞+投币+收藏)
  Future<bool> doTriple() async {
    final ok = await _repository.doTriple(bvid);
    if (ok && !_isDisposed) {
      state = state.copyWith(isLiked: true);
    }
    return ok;
  }

  /// 打开选集抽屉
  void openPartDrawer() {
    if (_isDisposed) return;
    _hideControlsTimer?.cancel();
    state = state.copyWith(showPartDrawer: true, showControls: true);
  }

  /// 关闭选集抽屉
  void closePartDrawer() {
    if (_isDisposed) return;
    state = state.copyWith(showPartDrawer: false);
    _resetHideControlsTimer();
  }
}

/// 播放器调试信息面板可见性 Notifier (默认关闭以保障大屏流畅度，支持遥控器控制栏一键切换)
class PlayerDebugOverlayNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;
  void setVisible(bool visible) => state = visible;
}

/// Provider 定义，兼容 Riverpod 3.x 规范，杜绝 legacy 依赖
final playerDebugOverlayProvider =
    NotifierProvider<PlayerDebugOverlayNotifier, bool>(
      PlayerDebugOverlayNotifier.new,
    );

/// Family Provider，基于 bvid 独立创建和管理播放器状态
final playerProvider = NotifierProvider.autoDispose
    .family<PlayerNotifier, PlayerState, String>(PlayerNotifier.new);
