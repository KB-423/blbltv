import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/player/global_player_manager.dart';
import '../../../../core/services/display_capability_service.dart';
import '../../../../core/storage/storage_service.dart';
import '../../../player/data/repositories/player_repository.dart';
import '../../../player/presentation/ugc/tv_ugc_player_contract.dart';
import '../../data/models/bangumi_episode_model.dart';
import '../../data/models/bangumi_pay_info.dart';
import '../../data/repositories/bangumi_repository.dart';
import 'bangumi_player_state.dart';

/// TV 番剧播放器状态机 (绑定全局唯一播放器内核，自身记录番剧与选集状态)
class BangumiPlayerNotifier extends Notifier<BangumiPlayerState> {
  final int seasonId;

  Timer? _hideControlsTimer;
  Timer? _heartbeatTimer;
  Timer? _purchasePollTimer;
  bool _isPollingPurchase = false;
  Duration _previewResumePosition = Duration.zero;
  bool _isDisposed = false;

  @visibleForTesting
  Duration get purchasePollInterval => const Duration(milliseconds: 2500);

  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<bool>? _bufferingSub;
  StreamSubscription<bool>? _completedSub;
  StreamSubscription<String>? _errorSub;

  TvUgcPlayMode _playMode = TvUgcPlayMode.sequential;
  List<String> _videoFallbackUrls = const <String>[];
  List<String> _audioFallbackUrls = const <String>[];
  int _currentCdnIndex = 0;
  int? _preferredInitialEpId;

  TvUgcPlayMode get playMode => _playMode;
  List<String> get videoFallbackUrls => _videoFallbackUrls;
  int get currentCdnIndex => _currentCdnIndex;

  void setInitialEpisodeId(int? epId) {
    if (epId == null || epId <= 0) return;
    _preferredInitialEpId = epId;
    if (!_isDisposed && state.episodes.isNotEmpty) {
      final matchedIdx = state.episodes.indexWhere((e) => e.id == epId);
      if (matchedIdx >= 0 && matchedIdx != state.currentEpIndex) {
        changeEpisode(matchedIdx);
      }
    }
  }

  void setPlayMode(TvUgcPlayMode mode) {
    _playMode = mode;
  }

  /// 切换当前剧集 CDN 线路并保留当前播放进度
  Future<void> selectCdnLine(int index) async {
    if (_isDisposed) return;
    final candidates = <String>[
      if (state.currentPlayUrl.isNotEmpty) state.currentPlayUrl,
      ..._videoFallbackUrls,
    ];
    if (index < 0 || index >= candidates.length) return;
    _currentCdnIndex = index;
    final primaryUrl = candidates[index];
    final fallbacks = <String>[
      for (var i = 0; i < candidates.length; i++)
        if (i != index) candidates[i],
    ];
    await _setupController(
      primaryUrl,
      audioUrl: state.currentAudioUrl,
      videoFallbackUrls: fallbacks,
      audioFallbackUrls: _audioFallbackUrls,
      targetQn: state.currentQn,
      startPosition: currentPosition,
    );
  }

  late final BangumiRepository _bangumiRepository;
  late final PlayerRepository _playerRepository;
  late final StorageService _storageService;

  BangumiPlayerNotifier(this.seasonId);

  String get _ownerId => 'bangumi:$seasonId';
  GlobalPlayerManager get _kernel =>
      ref.read(globalPlayerManagerProvider.notifier);

  Duration get currentPosition {
    final pos = _kernel.currentPositionFor(_ownerId);
    return pos > Duration.zero ? pos : state.position;
  }

  void pause() => _kernel.pauseFor(_ownerId);

  @override
  BangumiPlayerState build() {
    _isDisposed = false;
    _bangumiRepository = ref.read(bangumiRepositoryProvider);
    _playerRepository = ref.read(playerRepositoryProvider);
    _storageService = ref.read(storageServiceProvider);

    ref.onDispose(() {
      _stopAndDispose();
    });

    Future.microtask(() => _initSeason(seasonId));

    return BangumiPlayerState(seasonId: seasonId);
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

  /// 瞬间静音并暂停，专用于退出路由触发的第 0 毫秒切断音频
  void pauseAndStopAudio() {
    if (_isDisposed) return;
    reportHistoryHeartbeat();
    _kernel.stopAudioFor(_ownerId);
  }

  void _stopAndDispose() {
    if (_isDisposed) return;
    reportHistoryHeartbeat();
    _isDisposed = true;

    _hideControlsTimer?.cancel();
    _heartbeatTimer?.cancel();
    _stopPurchasePolling();
    _cancelSubscriptions();

    Future.microtask(() {
      try {
        if (ref.mounted) {
          _kernel.unbindOwner(_ownerId);
        }
      } catch (e) {
        debugPrint('[BangumiPlayer] 销毁解绑内核异常: $e');
      }
    });
  }

  /// 向 B 站官方上报播放心跳进度，确保番剧观看记录真实同步至云端历史
  void reportHistoryHeartbeat() {
    if (_isDisposed) return;
    try {
      if (state.episodes.isNotEmpty &&
          state.currentEpIndex < state.episodes.length) {
        final curEp = state.episodes[state.currentEpIndex];
        if (curEp.bvid.isNotEmpty && curEp.cid > 0) {
          final playedSec = currentPosition.inSeconds;
          _storageService.saveBangumiProgress(
            seasonId,
            epId: curEp.id,
            seconds: playedSec,
          );
          _playerRepository.reportHeartbeat(
            bvid: curEp.bvid,
            cid: curEp.cid,
            playedTime: playedSec,
            duration: state.duration.inSeconds,
            type: 4,
            subType: 0,
            epid: curEp.id,
            sid: seasonId,
          );
        }
      }
    } catch (e) {
      debugPrint('[BangumiPlayer] 心跳上报异常: $e');
    }
  }

  String _resolvePurchaseUrl(
    BangumiEpisodeModel? episode,
    BangumiPayInfo? base,
  ) {
    final epShare = episode?.shareUrl.trim() ?? '';
    if (epShare.isNotEmpty) return epShare;
    final epLink = episode?.link.trim() ?? '';
    if (epLink.isNotEmpty) return epLink;
    final baseUrl = base?.purchaseUrl.trim() ?? '';
    if (baseUrl.isNotEmpty) return baseUrl;
    return 'https://www.bilibili.com/bangumi/play/ss$seasonId';
  }

  BangumiEpisodeModel? get _currentEpisode {
    if (state.episodes.isEmpty) return null;
    if (state.currentEpIndex < 0 ||
        state.currentEpIndex >= state.episodes.length) {
      return null;
    }
    return state.episodes[state.currentEpIndex];
  }

  Future<BangumiPayInfo?> _refreshUserStatus({
    BangumiEpisodeModel? episode,
  }) async {
    final liveStatus = await _bangumiRepository.fetchSeasonUserStatus(seasonId);
    if (_isDisposed || !ref.mounted || liveStatus == null) return null;
    final base = state.payInfo ?? BangumiPayInfo(purchaseUrl: _resolvePurchaseUrl(episode, null));
    final merged = base
        .mergeUserStatus(liveStatus)
        .copyWith(purchaseUrl: _resolvePurchaseUrl(episode, base));
    state = state.copyWith(payInfo: merged);
    return merged;
  }

  /// 初始化番剧并起播
  Future<void> _initSeason(int seasonId, {int targetEpIndex = 0}) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final content =
          await _bangumiRepository.fetchSeasonPlayableContent(seasonId);
      if (_isDisposed) return;

      final episodes = content.episodes;
      if (episodes.isEmpty) {
        final pubHint = content.pubTimeShow.isNotEmpty
            ? '（${content.pubTimeShow}）'
            : '';
        state = state.copyWith(
          seasonTitle: content.seasonTitle,
          isLoading: false,
          error: '该作品正片尚未上线$pubHint，暂无可播放内容',
        );
        return;
      }

      final displaySeasonTitle = content.isTrailerOnly
          ? '${content.seasonTitle}（正片${content.pubTimeShow.isNotEmpty ? content.pubTimeShow : '未上线'} · 仅预告）'
          : content.seasonTitle;

      // 优先定位外部指定的 epId，否则自动恢复上次观看的集数与播放进度
      var validIndex = targetEpIndex.clamp(0, episodes.length - 1).toInt();
      var resumePosition = Duration.zero;
      final saved = _storageService.getBangumiProgress(seasonId);
      final preferredEpId = _preferredInitialEpId;
      if (preferredEpId != null) {
        final matchedIdx = episodes.indexWhere((e) => e.id == preferredEpId);
        if (matchedIdx >= 0) {
          validIndex = matchedIdx;
          if (saved != null && saved.$1 == preferredEpId && saved.$2 > 5) {
            resumePosition = Duration(seconds: saved.$2);
          }
        }
      } else if (targetEpIndex == 0 && saved != null) {
        final (savedEpId, savedSec) = saved;
        final matchedIdx = episodes.indexWhere((e) => e.id == savedEpId);
        if (matchedIdx >= 0) {
          validIndex = matchedIdx;
          if (savedSec > 5) {
            resumePosition = Duration(seconds: savedSec);
          }
        }
      }

      final currentEp = episodes[validIndex];
      final initialPayInfo = (content.payInfo ?? const BangumiPayInfo()).copyWith(
        purchaseUrl: _resolvePurchaseUrl(currentEp, content.payInfo),
      );

      state = state.copyWith(
        seasonTitle: displaySeasonTitle,
        episodes: episodes,
        currentEpIndex: validIndex,
        payInfo: initialPayInfo,
      );

      // 并行拉取当前账号实时价格与弹窗文案，不阻塞首帧起播
      unawaited(_refreshUserStatus(episode: currentEp));

      await _playEpisode(currentEp, startPosition: resumePosition);
    } catch (e) {
      if (_isDisposed) return;
      debugPrint('[BangumiPlayer] 初始化番剧异常: $e');
      state = state.copyWith(
        isLoading: false,
        error: '番剧加载失败: $e',
      );
    }
  }

  /// 播放指定剧集
  Future<void> _playEpisode(
    BangumiEpisodeModel episode, {
    Duration startPosition = Duration.zero,
  }) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final preferredQn = _storageService.preferredQuality;
      final playInfo = await _playerRepository.fetchPlayUrl(
        bvid: episode.bvid,
        cid: episode.cid,
        epId: episode.id,
        isBangumi: true,
        qn: preferredQn,
      );
      if (_isDisposed) return;

      _videoFallbackUrls = playInfo.videoFallbackUrls;
      _audioFallbackUrls = playInfo.audioFallbackUrls;
      _currentCdnIndex = 0;
      await _storageService.setPreferredQuality(playInfo.currentQn);

      final updatedPayInfo = (state.payInfo ?? const BangumiPayInfo()).copyWith(
        purchaseUrl: _resolvePurchaseUrl(episode, state.payInfo),
      );

      if (!playInfo.isPreview) {
        _stopPurchasePolling();
      }

      state = state.copyWith(
        currentPlayUrl: playInfo.playUrl,
        currentAudioUrl: playInfo.audioUrl,
        currentQn: playInfo.currentQn,
        qualities: playInfo.qualities,
        isPreview: playInfo.isPreview,
        payInfo: updatedPayInfo,
        showPurchaseDialog: playInfo.isPreview ? state.showPurchaseDialog : false,
        isCheckingPurchase: playInfo.isPreview ? state.isCheckingPurchase : false,
        purchaseStatusMessage: playInfo.isPreview
            ? state.purchaseStatusMessage
            : null,
      );

      if (playInfo.isPreview) {
        unawaited(_refreshUserStatus(episode: episode));
      }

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
      if (_isDisposed) return;
      debugPrint('[BangumiPlayer] 播放剧集失败: $e');
      state = state.copyWith(
        isLoading: false,
        error: '剧集加载失败: $e',
      );
    }
  }

  /// 绑定全局唯一播放器内核并原子挂入番剧音视频双轨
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

    try {
      final epoch = await _kernel.bindOwner(_ownerId);
      if (_isDisposed) return;

      final bool isHdrQn = targetQn == 125 || targetQn == 126;
      final bool shouldUseHdr =
          isHdrQn && ref.read(displayCapabilityProvider).isHdrSupported;

      bool isWaitingInitialSeek = startPosition > Duration.zero;

      _posSub = _kernel.positionStreamFor(_ownerId).listen((pos) {
        if (!_isDisposed && ref.mounted) {
          if (isWaitingInitialSeek) {
            if (pos == Duration.zero) return;
            isWaitingInitialSeek = false;
          }
          state = state.copyWith(position: pos);
        }
      });

      _durSub = _kernel.durationStreamFor(_ownerId).listen((dur) {
        if (!_isDisposed && ref.mounted && dur > Duration.zero) {
          state = state.copyWith(duration: dur);
        }
      });

      _playingSub = _kernel.playingStreamFor(_ownerId).listen((isPlaying) {
        if (!_isDisposed && ref.mounted) {
          state = state.copyWith(isPlaying: isPlaying);
        }
      });

      _bufferingSub = _kernel.bufferingStreamFor(_ownerId).listen((isBuffering) {
        if (!_isDisposed && ref.mounted) {
          state = state.copyWith(isBuffering: isBuffering);
        }
      });

      _completedSub = _kernel.completedStreamFor(_ownerId).listen((completed) {
        if (!_isDisposed && ref.mounted && completed) {
          _onPlaybackCompleted();
        }
      });

      _errorSub = _kernel.errorStreamFor(_ownerId).listen((err) {
        debugPrint('[BangumiPlayer] MediaKit 错误: $err');
      });

      await _kernel.setVolumeFor(_ownerId, 100.0);
      final mounted = await _kernel.mountMedia(
        ownerId: _ownerId,
        epoch: epoch,
        videoUrl: videoUrl,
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

      if (!_isDisposed && ref.mounted) {
        state = state.copyWith(
          isLoading: false,
          isPlaying: true,
          currentQn: targetQn,
          error: null,
        );
        _resetHideControlsTimer();

        reportHistoryHeartbeat();
        _heartbeatTimer = Timer.periodic(const Duration(seconds: 15), (_) {
          reportHistoryHeartbeat();
        });
      }
    } catch (e) {
      if (_isDisposed) return;
      debugPrint('[BangumiPlayer] 初始化播放引擎异常: $e');
      state = state.copyWith(
        isLoading: false,
        error: '播放引擎初始化失败: $e',
      );
    }
  }

  /// 剧集播放完成自动连播下一集；若当前为付费试看片段则弹出官方扫码购买弹窗
  void _onPlaybackCompleted() {
    if (state.isPreview) {
      _previewResumePosition = currentPosition;
      openPurchaseDialog(triggeredByPreviewEnd: true);
      return;
    }
    if (_playMode == TvUgcPlayMode.singleLoop) {
      _kernel.seekToFor(_ownerId, Duration.zero);
      _kernel.playFor(_ownerId);
      return;
    }
    if (_playMode == TvUgcPlayMode.pauseAtEnd) {
      return;
    }
    final nextIndex = state.currentEpIndex + 1;
    if (nextIndex < state.episodes.length) {
      debugPrint('[BangumiPlayer] 当前集播放完毕，自动连播下一集: index=$nextIndex');
      changeEpisode(nextIndex);
    }
  }

  /// 测试用入口：模拟播放结束事件（验证试看结束弹窗逻辑）
  @visibleForTesting
  void handlePlaybackCompletedForTest() => _onPlaybackCompleted();

  /// 打开官方扫码购买弹窗并开始轮询购买状态
  void openPurchaseDialog({bool triggeredByPreviewEnd = false}) {
    if (_isDisposed || !ref.mounted) return;
    _hideControlsTimer?.cancel();
    if (currentPosition > Duration.zero) {
      _previewResumePosition = currentPosition;
    }
    _kernel.pauseFor(_ownerId);

    final message = triggeredByPreviewEnd
        ? '试看已结束，使用手机哔哩哔哩扫码购买后将自动从当前进度续播'
        : '使用手机哔哩哔哩扫码前往官方页面购买，支付完成后将自动解锁完整正片';

    state = state.copyWith(
      showPurchaseDialog: true,
      showControls: false,
      showEpisodeDrawer: false,
      showQualityPanel: false,
      isCheckingPurchase: false,
      purchaseStatusMessage: message,
    );

    unawaited(_refreshUserStatus(episode: _currentEpisode));
    _startPurchasePolling();
  }

  /// 关闭购买弹窗并停止轮询
  void closePurchaseDialog() {
    _stopPurchasePolling();
    if (_isDisposed || !ref.mounted) return;
    if (!state.showPurchaseDialog &&
        !state.isCheckingPurchase &&
        state.purchaseStatusMessage == null) {
      return;
    }
    state = state.copyWith(
      showPurchaseDialog: false,
      isCheckingPurchase: false,
      purchaseStatusMessage: null,
    );
  }

  void _startPurchasePolling() {
    _stopPurchasePolling();
    _purchasePollTimer = Timer.periodic(purchasePollInterval, (_) {
      unawaited(pollPurchaseStatusOnce());
    });
  }

  void _stopPurchasePolling() {
    _purchasePollTimer?.cancel();
    _purchasePollTimer = null;
  }

  /// 单次轮询当前账号购买权益，若检测到已购则自动重新拉流解锁续播
  @visibleForTesting
  Future<void> pollPurchaseStatusOnce() async {
    if (_isDisposed ||
        !ref.mounted ||
        !state.showPurchaseDialog ||
        _isPollingPurchase) {
      return;
    }
    _isPollingPurchase = true;
    try {
      final merged = await _refreshUserStatus(episode: _currentEpisode);
      if (_isDisposed || !ref.mounted || !state.showPurchaseDialog) return;
      if (merged != null && merged.isEntitled) {
        await checkPurchaseAndResume();
      }
    } finally {
      _isPollingPurchase = false;
    }
  }

  /// 核验购买状态并在确认解锁后从断点续播完整正片
  Future<bool> checkPurchaseAndResume() async {
    if (_isDisposed || !ref.mounted || state.isCheckingPurchase) return false;
    final currentEp = _currentEpisode;
    if (currentEp == null) return false;

    state = state.copyWith(
      isCheckingPurchase: true,
      purchaseStatusMessage: '正在核验购买状态...',
    );

    try {
      await _refreshUserStatus(episode: currentEp);
      if (_isDisposed || !ref.mounted) return false;

      final preferredQn = _storageService.preferredQuality;
      final playInfo = await _playerRepository.fetchPlayUrl(
        bvid: currentEp.bvid,
        cid: currentEp.cid,
        epId: currentEp.id,
        isBangumi: true,
        qn: preferredQn,
      );
      if (_isDisposed || !ref.mounted) return false;

      if (!playInfo.isPreview) {
        _stopPurchasePolling();
        _videoFallbackUrls = playInfo.videoFallbackUrls;
        _audioFallbackUrls = playInfo.audioFallbackUrls;
        _currentCdnIndex = 0;
        await _storageService.setPreferredQuality(playInfo.currentQn);

        state = state.copyWith(
          showPurchaseDialog: false,
          isCheckingPurchase: false,
          purchaseStatusMessage: null,
          isPreview: false,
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
          startPosition: _previewResumePosition,
          videoWidth: playInfo.width,
          videoHeight: playInfo.height,
        );
        return true;
      }

      state = state.copyWith(
        isCheckingPurchase: false,
        purchaseStatusMessage: '暂未检测到购买生效，请确认手机端已完成支付后重试',
      );
      return false;
    } catch (e) {
      debugPrint('[BangumiPlayer] 核验购买状态异常: $e');
      if (_isDisposed || !ref.mounted) return false;
      state = state.copyWith(
        isCheckingPurchase: false,
        purchaseStatusMessage: '核验购买状态失败，请稍后重试',
      );
      return false;
    }
  }

  /// 切换剧集
  Future<void> changeEpisode(int index) async {
    if (index < 0 || index >= state.episodes.length) return;
    state = state.copyWith(
      currentEpIndex: index,
      showEpisodeDrawer: false,
    );
    await _playEpisode(state.episodes[index]);
  }

  /// 切换清晰度 (记忆续播)
  Future<void> changeQuality(int targetQn) async {
    if (targetQn == state.currentQn) {
      closeQualityPanel();
      return;
    }

    final curEp = state.episodes.isNotEmpty &&
            state.currentEpIndex < state.episodes.length
        ? state.episodes[state.currentEpIndex]
        : null;
    if (curEp == null) return;

    final currentPos = currentPosition;
    state = state.copyWith(isLoading: true, showQualityPanel: false);

    try {
      final playInfo = await _playerRepository.fetchPlayUrl(
        bvid: curEp.bvid,
        cid: curEp.cid,
        epId: curEp.id,
        isBangumi: true,
        qn: targetQn,
      );
      if (_isDisposed) return;

      _videoFallbackUrls = playInfo.videoFallbackUrls;
      _audioFallbackUrls = playInfo.audioFallbackUrls;
      _currentCdnIndex = 0;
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
      debugPrint('[BangumiPlayer] 切换画质异常: $e');
      state = state.copyWith(
        isLoading: false,
        error: '画质切换失败: $e',
      );
    }
  }

  void togglePlay() {
    _kernel.togglePlayFor(_ownerId);
    _resetHideControlsTimer();
  }

  void seekTo(Duration target) {
    _kernel.seekToFor(_ownerId, target);
    _resetHideControlsTimer();
  }

  void seekForward({int seconds = 10}) {
    seekTo(currentPosition + Duration(seconds: seconds));
  }

  void seekBackward({int seconds = 10}) {
    final target = currentPosition - Duration(seconds: seconds);
    seekTo(target < Duration.zero ? Duration.zero : target);
  }

  void toggleControls() {
    if (state.showControls) {
      hideControls();
    } else {
      showControlsTemporarily();
    }
  }

  void showControlsTemporarily() {
    state = state.copyWith(showControls: true);
    _resetHideControlsTimer();
  }

  void hideControls() {
    _hideControlsTimer?.cancel();
    state = state.copyWith(
      showControls: false,
      showQualityPanel: false,
      showEpisodeDrawer: false,
    );
  }

  void _resetHideControlsTimer() {
    _hideControlsTimer?.cancel();
    if (!state.showQualityPanel && !state.showEpisodeDrawer) {
      _hideControlsTimer = Timer(const Duration(seconds: 5), () {
        if (!_isDisposed && ref.mounted && state.showControls) {
          state = state.copyWith(showControls: false);
        }
      });
    }
  }

  void openEpisodeDrawer() {
    _hideControlsTimer?.cancel();
    state = state.copyWith(
      showEpisodeDrawer: true,
      showQualityPanel: false,
      showControls: true,
    );
  }

  void closeEpisodeDrawer() {
    state = state.copyWith(showEpisodeDrawer: false);
    _resetHideControlsTimer();
  }

  void openQualityPanel() {
    _hideControlsTimer?.cancel();
    state = state.copyWith(
      showQualityPanel: true,
      showEpisodeDrawer: false,
      showControls: true,
    );
  }

  void closeQualityPanel() {
    state = state.copyWith(showQualityPanel: false);
    _resetHideControlsTimer();
  }

  Future<void> retry() async {
    await _initSeason(seasonId, targetEpIndex: state.currentEpIndex);
  }
}

/// Bangumi Player Provider (基于 seasonId autoDispose)
final bangumiPlayerProvider = NotifierProvider.autoDispose
    .family<BangumiPlayerNotifier, BangumiPlayerState, int>(
  BangumiPlayerNotifier.new,
);
