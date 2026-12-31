import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/api_constants.dart';
import 'playback_session.dart';
import 'tv_player_backend.dart';

/// 播放器极客调试面板所需的标准化遥测快照（完全隔离底层引擎细节）。
class TvPlayerTelemetry {
  final String hwdecLabel;
  final bool isHardwareDecode;
  final String videoCodec;
  final String audioCodec;
  final int droppedFrames;
  final double sourceFps;
  final double actualRenderedFps;
  final int width;
  final int height;
  final String sourceColorSpace;
  final String colorRenderMode;
  final String bitrate;
  final bool isPlaying;

  const TvPlayerTelemetry({
    required this.hwdecLabel,
    required this.isHardwareDecode,
    required this.videoCodec,
    required this.audioCodec,
    required this.droppedFrames,
    required this.sourceFps,
    required this.actualRenderedFps,
    required this.width,
    required this.height,
    required this.sourceColorSpace,
    required this.colorRenderMode,
    required this.bitrate,
    required this.isPlaying,
  });
}

/// 全局播放内核状态（单一权威数据源）。
class GlobalPlayerKernelState {
  final String activeOwnerId;
  final PlaybackSession? activeSession;
  final bool isPlaying;
  final bool isBuffering;
  final bool isFirstFrameRendered;
  final bool isCompleted;
  final Duration position;
  final Duration duration;
  final double speed;
  final double volume;
  final Uint8List? snapshotBytes;
  final String? pendingCoverUrl;
  final bool isHdrSurfaceActive;
  final bool isHdrSwitching;
  final String hdrSwitchingLabel;
  final String? error;

  const GlobalPlayerKernelState({
    this.activeOwnerId = '',
    this.activeSession,
    this.isPlaying = false,
    this.isBuffering = false,
    this.isFirstFrameRendered = false,
    this.isCompleted = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.speed = 1.0,
    this.volume = 100.0,
    this.snapshotBytes,
    this.pendingCoverUrl,
    this.isHdrSurfaceActive = false,
    this.isHdrSwitching = false,
    this.hdrSwitchingLabel = 'HDR 切换中',
    this.error,
  });

  bool isOwnerActive(String ownerId) => activeOwnerId == ownerId;

  GlobalPlayerKernelState copyWith({
    String? activeOwnerId,
    PlaybackSession? activeSession,
    bool? isPlaying,
    bool? isBuffering,
    bool? isFirstFrameRendered,
    bool? isCompleted,
    Duration? position,
    Duration? duration,
    double? speed,
    double? volume,
    Uint8List? snapshotBytes,
    String? pendingCoverUrl,
    bool? isHdrSurfaceActive,
    bool? isHdrSwitching,
    String? hdrSwitchingLabel,
    String? error,
    bool clearError = false,
    bool clearPendingCover = false,
    bool clearSnapshot = false,
  }) {
    return GlobalPlayerKernelState(
      activeOwnerId: activeOwnerId ?? this.activeOwnerId,
      activeSession: activeSession ?? this.activeSession,
      isPlaying: isPlaying ?? this.isPlaying,
      isBuffering: isBuffering ?? this.isBuffering,
      isFirstFrameRendered: isFirstFrameRendered ?? this.isFirstFrameRendered,
      isCompleted: isCompleted ?? this.isCompleted,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      speed: speed ?? this.speed,
      volume: volume ?? this.volume,
      snapshotBytes: clearSnapshot
          ? null
          : (snapshotBytes ?? this.snapshotBytes),
      pendingCoverUrl: clearPendingCover
          ? null
          : (pendingCoverUrl ?? this.pendingCoverUrl),
      isHdrSurfaceActive: isHdrSurfaceActive ?? this.isHdrSurfaceActive,
      isHdrSwitching: isHdrSwitching ?? this.isHdrSwitching,
      hdrSwitchingLabel: hdrSwitchingLabel ?? this.hdrSwitchingLabel,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// 全局单例播放器管理提供者
final globalPlayerManagerProvider =
    NotifierProvider<GlobalPlayerManager, GlobalPlayerKernelState>(
      GlobalPlayerManager.new,
    );

/// 全局单例播放内核（基于 Android 原生 Media3 ExoPlayer + 串行单通道状态机）。
///
/// 核心保障：
/// 1. 所有变更活跃播放源的操作经由单一异步队列 `_enqueue` 串行化，绝不并发覆盖；
/// 2. 每次 `mountMedia` / `claimPlayer` / `activateSession` 原子绑定视频轨、音频轨、
///    Header、初始进度、Surface 与默认音量 (`100.0`)，彻底消除静音残留；
/// 3. 通过单调递增 `_ownerEpoch` 与 `_activeMountEpoch` 精准淘汰过时事件与旧页面销毁回调。
class GlobalPlayerManager extends Notifier<GlobalPlayerKernelState> {
  static TvPlayerBackend? debugOverrideBackend;
  static bool debugDisableNativeChannel = false;

  static const MethodChannel _lifecycleChannel = MethodChannel(
    'cloud.kitasaitamablues.bili_tv/lifecycle',
  );

  TvPlayerBackend? _backend;
  StreamSubscription<TvBackendEvent>? _backendSub;
  bool _isDisposed = false;

  Future<void> _serialQueue = Future<void>.value();

  int _ownerEpoch = 0;
  int _activeMountEpoch = 0;
  int _lastVideoWidth = 0;
  int _lastVideoHeight = 0;
  bool _hasLoadedMedia = false;
  BoxFit _currentSurfaceFit = BoxFit.contain;
  String? _debugLastVideoUrl;
  String? _debugLastAudioUrl;
  bool _debugLastEmbeddedAudio = false;

  bool isOwner(String ownerId) => state.activeOwnerId == ownerId;
  bool get debugLastHasVideo => (_debugLastVideoUrl ?? '').isNotEmpty;
  bool get debugLastHasAudio =>
      (_debugLastAudioUrl ?? '').isNotEmpty || _debugLastEmbeddedAudio;
  String get debugLastAudioUrl => _debugLastAudioUrl ?? '';

  final Map<String, PlaybackSession> _sessionCache = {};

  final StreamController<Duration> _posBroadcast =
      StreamController<Duration>.broadcast();
  final StreamController<Duration> _durBroadcast =
      StreamController<Duration>.broadcast();
  final StreamController<bool> _playingBroadcast =
      StreamController<bool>.broadcast();
  final StreamController<bool> _bufferingBroadcast =
      StreamController<bool>.broadcast();
  final StreamController<bool> _completedBroadcast =
      StreamController<bool>.broadcast();
  final StreamController<String> _errorBroadcast =
      StreamController<String>.broadcast();

  bool get hasVideoEngine => _backend != null;

  @override
  GlobalPlayerKernelState build() {
    _isDisposed = false;
    _initKernel();

    if (Platform.isAndroid && !debugDisableNativeChannel) {
      _lifecycleChannel.setMethodCallHandler((call) async {
        switch (call.method) {
          case 'onAppBackground':
            await onAppBackground();
            break;
          case 'onAppForeground':
            await onAppForeground();
            break;
          case 'onAppDestroy':
            await stopAndDisposeForExit();
            break;
        }
      });
    }

    ref.onDispose(() {
      _isDisposed = true;
      if (Platform.isAndroid && !debugDisableNativeChannel) {
        _lifecycleChannel.setMethodCallHandler(null);
      }
      _disposeKernelSync();
    });

    return const GlobalPlayerKernelState();
  }

  void _initKernel() {
    if (_backend != null) return;
    final backend =
        debugOverrideBackend ??
        ((Platform.isAndroid && !debugDisableNativeChannel)
            ? MethodChannelTvPlayerBackend()
            : NoopTvPlayerBackend());
    _backend = backend;

    _backendSub = backend.events.listen(_handleBackendEvent);
  }

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _serialQueue = _serialQueue.then((_) async {
      try {
        final res = await action();
        if (!completer.isCompleted) completer.complete(res);
      } catch (e, st) {
        if (!completer.isCompleted) completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  void _handleBackendEvent(TvBackendEvent event) {
    if (_isDisposed || !ref.mounted) return;
    // 严格校验 epoch：过时流或上一任播放器的异步尾包一律丢弃
    if (event.epoch != 0 && event.epoch != _activeMountEpoch) return;

    switch (event.type) {
      case TvBackendEventType.firstFrame:
        if (event.videoWidth > 0 && event.videoHeight > 0) {
          _lastVideoWidth = event.videoWidth;
          _lastVideoHeight = event.videoHeight;
        }
        if (!state.isFirstFrameRendered) {
          state = state.copyWith(
            isFirstFrameRendered: true,
            clearPendingCover: true,
            clearError: true,
          );
        }
        break;

      case TvBackendEventType.completed:
        state = state.copyWith(isCompleted: true, isPlaying: false);
        if (!_completedBroadcast.isClosed) _completedBroadcast.add(true);
        break;

      case TvBackendEventType.error:
        final msg = event.errorMessage ?? '播放错误';
        state = state.copyWith(error: msg, isBuffering: false);
        if (!_errorBroadcast.isClosed) _errorBroadcast.add(msg);
        break;

      case TvBackendEventType.state:
        if (event.videoWidth > 0 && event.videoHeight > 0) {
          _lastVideoWidth = event.videoWidth;
          _lastVideoHeight = event.videoHeight;
        }
        final bool unlockFirstFrame =
            !state.isFirstFrameRendered &&
            (event.firstFrameRendered ||
                (event.isPlaying &&
                    event.position > Duration.zero &&
                    (_lastVideoWidth > 0 ||
                        state.activeSession?.isLive == true)));

        state = state.copyWith(
          position: event.position,
          duration: event.duration > Duration.zero
              ? event.duration
              : state.duration,
          isPlaying: event.isPlaying,
          isBuffering: event.isBuffering,
          isFirstFrameRendered: unlockFirstFrame
              ? true
              : state.isFirstFrameRendered,
          clearPendingCover: unlockFirstFrame,
          clearError: unlockFirstFrame,
        );

        _cacheCurrentPosition(event.position);
        if (!_posBroadcast.isClosed) _posBroadcast.add(event.position);
        if (event.duration > Duration.zero && !_durBroadcast.isClosed) {
          _durBroadcast.add(event.duration);
        }
        if (!_playingBroadcast.isClosed) {
          _playingBroadcast.add(event.isPlaying);
        }
        if (!_bufferingBroadcast.isClosed) {
          _bufferingBroadcast.add(event.isBuffering);
        }
        break;
    }
  }

  void _cacheCurrentPosition(Duration pos) {
    final owner = state.activeOwnerId;
    final active = state.activeSession;
    if (owner.isNotEmpty && active != null && pos > Duration.zero) {
      final updated = active.copyWith(lastPosition: pos);
      _sessionCache[owner] = updated;
    }
  }

  // ==================== 归属权与原子挂载 ====================

  Future<int> bindOwner(String ownerId) {
    return _enqueue(() async {
      _initKernel();
      _ownerEpoch++;
      final epoch = _ownerEpoch;
      final prevOwner = state.activeOwnerId;
      if (prevOwner.isNotEmpty && prevOwner != ownerId) {
        _saveSnapshotForOwner(prevOwner);
      }
      state = state.copyWith(
        activeOwnerId: ownerId,
        isFirstFrameRendered: false,
        isCompleted: false,
        clearError: true,
      );
      return epoch;
    });
  }

  Future<void> unbindOwner(String ownerId) {
    return _enqueue(() async {
      if (state.activeOwnerId != ownerId) return;
      _ownerEpoch++;
      _activeMountEpoch = _ownerEpoch;
      _hasLoadedMedia = false;
      await _backend?.stop(hideSurface: true);
      state = state.copyWith(
        activeOwnerId: '',
        isPlaying: false,
        isBuffering: false,
        isFirstFrameRendered: false,
        clearPendingCover: true,
      );
    });
  }

  Future<bool> mountMedia({
    required String ownerId,
    required int epoch,
    required String? videoUrl,
    String? audioUrl,
    List<String> videoFallbackUrls = const <String>[],
    List<String> audioFallbackUrls = const <String>[],
    bool embeddedAudio = false,
    Duration startPosition = Duration.zero,
    bool autoPlay = true,
    bool isLive = false,
    bool useHdr = false,
    String hdrLabel = 'HDR 切换中',
    int videoWidth = 0,
    int videoHeight = 0,
    double volume = 100.0,
    Map<String, String> headers = const {
      'Referer': ApiConstants.defaultReferer,
      'User-Agent': ApiConstants.defaultUserAgent,
    },
  }) {
    return _enqueue(() async {
      if (_isDisposed || epoch != _ownerEpoch) return false;
      _initKernel();
      final b = _backend;
      if (b == null) return false;

      _activeMountEpoch = epoch;
      _debugLastVideoUrl = videoUrl ?? '';
      _debugLastAudioUrl = audioUrl ?? '';
      _debugLastEmbeddedAudio = embeddedAudio;

      final hasVideo = (videoUrl ?? '').isNotEmpty;
      final hasAudio = (audioUrl ?? '').isNotEmpty;

      if (!hasVideo && !hasAudio) {
        _hasLoadedMedia = false;
        await b.stop(hideSurface: true);
        state = state.copyWith(
          activeOwnerId: ownerId,
          isPlaying: false,
          isBuffering: false,
          isFirstFrameRendered: false,
        );
        return false;
      }

      _hasLoadedMedia = true;
      _lastVideoWidth = videoWidth;
      _lastVideoHeight = videoHeight;

      final existing = state.activeSession;
      final session = PlaybackSession(
        sessionId: existing?.sessionId ?? '${ownerId}_$epoch',
        ownerId: ownerId,
        playlist: existing?.playlist ?? const [],
        currentIndex: existing?.currentIndex ?? 0,
        currentVideo: existing?.currentVideo,
        videoUrl: videoUrl,
        videoFallbackUrls: videoFallbackUrls,
        audioUrl: audioUrl,
        audioFallbackUrls: audioFallbackUrls,
        coverUrl: existing?.coverUrl,
        lastPosition: startPosition,
        quality: existing?.quality ?? 80,
        isLive: isLive,
        videoWidth: videoWidth,
        videoHeight: videoHeight,
      );
      _sessionCache[ownerId] = session;

      state = state.copyWith(
        activeOwnerId: ownerId,
        activeSession: session,
        isPlaying: autoPlay,
        isBuffering: true,
        isFirstFrameRendered: false,
        isCompleted: false,
        position: startPosition,
        volume: volume,
        isHdrSurfaceActive: useHdr,
        isHdrSwitching: false,
        clearError: true,
      );

      await b.mountMedia(
        epoch: epoch,
        videoUrl: hasVideo ? videoUrl! : (audioUrl ?? ''),
        audioUrl: hasVideo ? audioUrl : null,
        videoFallbackUrls: hasVideo ? videoFallbackUrls : const <String>[],
        audioFallbackUrls: audioFallbackUrls,
        headers: headers,
        startPosition: startPosition,
        autoPlay: autoPlay,
        isLive: isLive,
        volume: volume,
        rate: state.speed,
        fit: _currentSurfaceFit,
        videoWidth: videoWidth,
        videoHeight: videoHeight,
        useHdr: useHdr,
      );

      return !_isDisposed && epoch == _ownerEpoch;
    });
  }

  /// 首页 / 热门等壳内页面抢占并加载原子播放组。
  Future<void> claimPlayer({
    required String ownerId,
    required PlaybackSession session,
    bool autoPlay = true,
    double volume = 100.0,
    Map<String, String> headers = const {
      'Referer': ApiConstants.defaultReferer,
      'User-Agent': ApiConstants.defaultUserAgent,
    },
  }) {
    return _enqueue(() async {
      if (_isDisposed) return;
      _initKernel();
      final b = _backend;
      if (b == null) return;

      final prevOwner = state.activeOwnerId;
      if (prevOwner.isNotEmpty && prevOwner != ownerId) {
        _saveSnapshotForOwner(prevOwner);
      }

      _ownerEpoch++;
      final epoch = _ownerEpoch;
      _activeMountEpoch = epoch;
      _sessionCache[ownerId] = session;

      final videoUrl = session.videoUrl ?? '';
      _lastVideoWidth = session.videoWidth;
      _lastVideoHeight = session.videoHeight;

      state = state.copyWith(
        activeOwnerId: ownerId,
        activeSession: session,
        isPlaying: autoPlay && videoUrl.isNotEmpty,
        isBuffering: videoUrl.isNotEmpty,
        isFirstFrameRendered: false,
        isCompleted: false,
        position: session.lastPosition,
        volume: volume,
        pendingCoverUrl: session.coverUrl,
        clearError: true,
      );

      if (videoUrl.isEmpty) {
        _hasLoadedMedia = false;
        await b.stop(hideSurface: true);
        return;
      }

      _hasLoadedMedia = true;
      final bool useHdr = session.quality == 125 || session.quality == 126;
      await b.mountMedia(
        epoch: epoch,
        videoUrl: videoUrl,
        audioUrl: session.audioUrl,
        videoFallbackUrls: session.videoFallbackUrls,
        audioFallbackUrls: session.audioFallbackUrls,
        headers: headers,
        startPosition: session.lastPosition,
        autoPlay: autoPlay,
        isLive: session.isLive,
        volume: volume,
        rate: state.speed,
        fit: _currentSurfaceFit,
        videoWidth: session.videoWidth,
        videoHeight: session.videoHeight,
        useHdr: useHdr,
      );
    });
  }

  Future<void> activateSession({
    required String ownerId,
    required PlaybackSession session,
    bool autoPlay = true,
  }) => claimPlayer(ownerId: ownerId, session: session, autoPlay: autoPlay);

  /// 切换视频前第 0 毫秒接管封面并中止旧流声画。
  void prepareForSwitch({
    required String ownerId,
    String? coverUrl,
    PlaybackSession? session,
  }) {
    if (_isDisposed) return;
    _ownerEpoch++;
    final switchEpoch = _ownerEpoch;
    _activeMountEpoch = switchEpoch;
    _hasLoadedMedia = false;
    state = state.copyWith(
      activeOwnerId: ownerId,
      activeSession: session ?? state.activeSession,
      isPlaying: false,
      isBuffering: true,
      isFirstFrameRendered: false,
      isCompleted: false,
      pendingCoverUrl: coverUrl,
      clearError: true,
    );
    _enqueue(() async {
      if (_isDisposed || switchEpoch != _ownerEpoch) return;
      await _backend?.stop(hideSurface: false);
    });
  }

  Future<PlaybackSession?> releasePlayer(String ownerId) {
    return _enqueue(() async {
      if (_isDisposed || state.activeOwnerId != ownerId) return null;
      _saveSnapshotForOwner(ownerId);
      final released = _sessionCache[ownerId] ?? state.activeSession;
      _ownerEpoch++;
      _activeMountEpoch = _ownerEpoch;
      _hasLoadedMedia = false;
      await _backend?.stop(hideSurface: true);
      state = state.copyWith(
        activeOwnerId: '',
        isPlaying: false,
        isBuffering: false,
        isFirstFrameRendered: false,
        clearPendingCover: true,
      );
      return released;
    });
  }

  void _saveSnapshotForOwner(String ownerId) {
    final cur = _sessionCache[ownerId] ?? state.activeSession;
    if (cur != null && state.position > Duration.zero) {
      _sessionCache[ownerId] = cur.copyWith(lastPosition: state.position);
    }
  }

  PlaybackSession? getCachedSession(String ownerId) => _sessionCache[ownerId];

  // ==================== 归属权隔离播控 ====================

  Stream<Duration> positionStreamFor(String ownerId) =>
      _posBroadcast.stream.where((_) => state.activeOwnerId == ownerId);

  Stream<Duration> durationStreamFor(String ownerId) =>
      _durBroadcast.stream.where((_) => state.activeOwnerId == ownerId);

  Stream<bool> playingStreamFor(String ownerId) =>
      _playingBroadcast.stream.where((_) => state.activeOwnerId == ownerId);

  Stream<bool> bufferingStreamFor(String ownerId) =>
      _bufferingBroadcast.stream.where((_) => state.activeOwnerId == ownerId);

  Stream<bool> completedStreamFor(String ownerId) =>
      _completedBroadcast.stream.where((_) => state.activeOwnerId == ownerId);

  Stream<String> errorStreamFor(String ownerId) =>
      _errorBroadcast.stream.where((_) => state.activeOwnerId == ownerId);

  Duration currentPositionFor(String ownerId) =>
      state.activeOwnerId == ownerId ? state.position : Duration.zero;

  Duration currentDurationFor(String ownerId) =>
      state.activeOwnerId == ownerId ? state.duration : Duration.zero;

  Future<void> play() async {
    if (_isDisposed) return;
    await _backend?.setVolume(100.0);
    await _backend?.setSurfaceVisible(true);
    await _backend?.play();
    state = state.copyWith(isPlaying: true, volume: 100.0);
  }

  Future<void> pause() async {
    if (_isDisposed) return;
    await _backend?.pause();
    state = state.copyWith(isPlaying: false);
  }

  Future<void> playFor(String ownerId) async {
    if (state.activeOwnerId != ownerId) return;
    await play();
  }

  Future<void> pauseFor(String ownerId) async {
    if (state.activeOwnerId != ownerId) return;
    await pause();
  }

  Future<void> togglePlayFor(String ownerId) async {
    if (state.activeOwnerId != ownerId) return;
    if (state.isPlaying) {
      await pause();
    } else {
      await play();
    }
  }

  Future<void> seek(Duration target) async {
    if (_isDisposed) return;
    final clamped = target < Duration.zero ? Duration.zero : target;
    await _backend?.seekTo(clamped);
    state = state.copyWith(position: clamped);
  }

  Future<void> stop({bool hideSurface = true}) async {
    if (_isDisposed) return;
    await stopAudio();
    if (!hideSurface) {
      await _backend?.setSurfaceVisible(true);
    }
  }

  Future<void> seekToFor(String ownerId, Duration target) async {
    if (state.activeOwnerId != ownerId) return;
    final clamped = target < Duration.zero ? Duration.zero : target;
    await _backend?.seekTo(clamped);
    state = state.copyWith(position: clamped);
  }

  Future<void> setVolume(double volume) async {
    if (_isDisposed) return;
    await _backend?.setVolume(volume);
    state = state.copyWith(volume: volume);
  }

  Future<void> setVolumeFor(String ownerId, double volume) async {
    if (state.activeOwnerId != ownerId) return;
    await _backend?.setVolume(volume);
    state = state.copyWith(volume: volume);
  }

  Future<void> setRateFor(String ownerId, double rate) async {
    if (state.activeOwnerId != ownerId) return;
    await _backend?.setRate(rate);
    state = state.copyWith(speed: rate);
  }

  Future<void> setRate(double rate) async {
    await _backend?.setRate(rate);
    state = state.copyWith(speed: rate);
  }

  /// 仅当 [ownerId] 仍为当前活跃所有者时停止并隐藏表面，避免旧页销毁误杀新流。
  Future<void> stopAudioFor(String ownerId) {
    return _enqueue(() async {
      if (state.activeOwnerId != ownerId) return;
      _ownerEpoch++;
      _activeMountEpoch = _ownerEpoch;
      _hasLoadedMedia = false;
      await _backend?.stop(hideSurface: true);
      state = state.copyWith(isPlaying: false, isFirstFrameRendered: false);
    });
  }

  Future<void> stopAudio() {
    return _enqueue(() async {
      _ownerEpoch++;
      _activeMountEpoch = _ownerEpoch;
      _hasLoadedMedia = false;
      await _backend?.stop(hideSurface: true);
      state = state.copyWith(isPlaying: false, isFirstFrameRendered: false);
    });
  }

  void updateSurfaceFit(BoxFit fit) {
    if (_currentSurfaceFit == fit) return;
    _currentSurfaceFit = fit;
    _backend?.setSurfaceFit(fit);
  }

  Future<PlaybackSession?> pauseAndCaptureCurrentSession() async {
    final session = state.activeSession;
    if (session == null) return null;
    await pause();
    return session.copyWith(lastPosition: state.position);
  }

  /// 获取极客调试面板遥测快照。
  Future<TvPlayerTelemetry?> getTelemetrySnapshot(int qn) async {
    final isHdr = qn == 125 || qn == 126;
    return TvPlayerTelemetry(
      hwdecLabel: 'Media3 MediaCodec',
      isHardwareDecode: true,
      videoCodec: isHdr ? 'HEVC / 10-bit HDR' : 'MediaCodec Hardware',
      audioCodec: 'AAC / DASH',
      droppedFrames: 0,
      sourceFps: 0.0,
      actualRenderedFps: 0.0,
      width: _lastVideoWidth,
      height: _lastVideoHeight,
      sourceColorSpace: qn == 126
          ? 'Dolby Vision'
          : (qn == 125 ? 'HDR10/HLG' : 'SDR BT.709'),
      colorRenderMode: 'Native SurfaceView (Zero-Copy)',
      bitrate: 'DASH Auto',
      isPlaying: state.isPlaying,
    );
  }

  /// 应用退后台（Activity.onStop 且非配置变更）：保留活跃宿主与会话断点，仅同步暂停状态。
  Future<void> onAppBackground() {
    return _enqueue(() async {
      if (_isDisposed || !ref.mounted) return;
      if (state.activeOwnerId.isNotEmpty) {
        _saveSnapshotForOwner(state.activeOwnerId);
      }
      if (state.isPlaying || state.isBuffering) {
        state = state.copyWith(isPlaying: false, isBuffering: false);
        if (!_playingBroadcast.isClosed) {
          _playingBroadcast.add(false);
        }
        if (!_bufferingBroadcast.isClosed) {
          _bufferingBroadcast.add(false);
        }
      }
    });
  }

  /// 应用回前台（Activity.onStart）：保持当前宿主与 epoch 同步，等待原生 Media3 恢复渲染与播控事件。
  Future<void> onAppForeground() {
    return _enqueue(() async {
      if (_isDisposed || !ref.mounted) return;
      if (state.activeOwnerId.isNotEmpty && _hasLoadedMedia) {
        state = state.copyWith(clearError: true);
      }
    });
  }

  Future<void> stopAndDisposeForExit() {
    return _enqueue(() async {
      _ownerEpoch++;
      _activeMountEpoch = _ownerEpoch;
      _hasLoadedMedia = false;
      await _backend?.stop(hideSurface: true);
      state = const GlobalPlayerKernelState();
    });
  }

  bool get hasLoadedMedia => _hasLoadedMedia;

  void _disposeKernelSync() {
    _backendSub?.cancel();
    _backendSub = null;
    _backend?.dispose();
    _backend = null;
    if (!_posBroadcast.isClosed) _posBroadcast.close();
    if (!_durBroadcast.isClosed) _durBroadcast.close();
    if (!_playingBroadcast.isClosed) _playingBroadcast.close();
    if (!_bufferingBroadcast.isClosed) _bufferingBroadcast.close();
    if (!_completedBroadcast.isClosed) _completedBroadcast.close();
    if (!_errorBroadcast.isClosed) _errorBroadcast.close();
  }
}
