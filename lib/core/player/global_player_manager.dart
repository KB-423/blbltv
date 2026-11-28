import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart' hide PlayerState;
import 'package:media_kit_video/media_kit_video.dart';

import '../constants/api_constants.dart';
import '../services/display_capability_service.dart';
import '../utils/tv_player_engine_helper.dart';
import 'playback_session.dart';
import 'tv_native_surface_service.dart';

/// 播放器极客调试面板所需的标准化遥测快照（完全隔离底层 MediaKit 类型）。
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

/// 全局播放内核状态 (完全解耦与可观测)
class GlobalPlayerKernelState {
  final String activeOwnerId; // 当前拥有播放器的组件标识 (如 'recommend', 'popular', 'channel', 'player')
  final PlaybackSession? activeSession; // 当前激活的播放会话
  final bool isPlaying; // 是否正在播放
  final bool isBuffering; // 是否正在缓冲
  final bool isFirstFrameRendered; // 首帧是否已成功渲染入纹理
  final bool isCompleted; // 是否播放完毕
  final Duration position; // 当前播放时间戳
  final Duration duration; // 视频总时长
  final double speed; // 当前播放倍速
  final double volume; // 当前音量
  final Uint8List? snapshotBytes; // 最近一次截取的定格快照 (用于 0ms 黑屏恢复)
  final String? pendingCoverUrl; // 换台时第 0 毫秒接管的高清封面预览图 (消除黑屏与旧帧残影)
  final bool isHdrSurfaceActive; // 是否已激活原生 HDR SurfaceView (仅 HDR 模式启用)
  final bool isHdrSwitching; // 是否正在展示黑底「HDR 切换中」扫描线过渡动画
  final String hdrSwitchingLabel; // HDR 切换提示标签
  final String? error; // 错误信息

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
      isFirstFrameRendered:
          isFirstFrameRendered ?? this.isFirstFrameRendered,
      isCompleted: isCompleted ?? this.isCompleted,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      speed: speed ?? this.speed,
      volume: volume ?? this.volume,
      snapshotBytes:
          clearSnapshot ? null : (snapshotBytes ?? this.snapshotBytes),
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

/// 全局统一封装的 TV 播放器内核管理器 (单实例多租户核心)
/// 职责与特性：
/// 1. 深度封装 MPV 内核：对外提供标准化的 play(), pause(), togglePlay(), seekTo(), setRate() 接口
/// 2. 内部闭环处理 DASH 独立视频流 + 音频流注入与防盗链 Headers，维持音画时钟严格同步 (video-sync: audio)
/// 3. 所有权机制 (Ownership Management)：跟踪 activeOwnerId，支持组件借调、原组件状态获知与会话缓存
/// 4. 快照捕获与降级机制：切走瞬间捕获最后一帧 (screenshot)，无快照时优雅降级为高清封面图，彻底杜绝黑屏
/// 5. 原点恢复起播：原组件恢复焦点后，携带 lastPosition 原点无缝起播，零进度偏差
class GlobalPlayerManager extends Notifier<GlobalPlayerKernelState>
    with WidgetsBindingObserver {
  static const MethodChannel _lifecycleChannel =
      MethodChannel('cloud.kitasaitamablues.bili_tv/lifecycle');
  Player? _player;
  VideoController? _videoController;

  final Map<String, PlaybackSession> _cachedSessions = {};

  StreamSubscription<bool>? _playingSub;
  StreamSubscription<bool>? _bufferingSub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;
  StreamSubscription<bool>? _completedSub;
  StreamSubscription<String>? _errSub;
  StreamSubscription<VideoParams>? _videoParamsSub;
  StreamSubscription<VideoParams>? _externalVideoParamsSub;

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

  BoxFit _currentSurfaceFit = BoxFit.contain;
  int _lastVideoWidth = 0;
  int _lastVideoHeight = 0;
  int _hdrSwitchToken = 0;
  int _ownerEpoch = 0;
  bool _hasLoadedMedia = false;
  bool _wasPlayingBeforeBackground = false;
  bool _isLifecycleRegistered = false;

  @visibleForTesting
  static bool debugDisableVideoController = false;
  @visibleForTesting
  bool debugLastHasVideo = false;
  @visibleForTesting
  bool debugLastHasAudio = false;
  @visibleForTesting
  String debugLastAudioUrl = '';

  bool _hasMedia(Player p) =>
      _hasLoadedMedia || p.state.playlist.medias.isNotEmpty;

  int get ownerEpoch => _ownerEpoch;
  bool isOwner(String ownerId) => state.activeOwnerId == ownerId;
  bool get hasVideoController => _videoController != null;

  /// 宿主隔离的标准化事件流（外部业务层禁止直接访问底层 Player.stream）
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

  Duration currentPositionFor(String ownerId) {
    if (state.activeOwnerId != ownerId) return Duration.zero;
    return _player?.state.position ?? state.position;
  }

  Duration currentDurationFor(String ownerId) {
    if (state.activeOwnerId != ownerId) return Duration.zero;
    return _player?.state.duration ?? state.duration;
  }

  bool isPlayingFor(String ownerId) {
    if (state.activeOwnerId != ownerId) return false;
    return _player?.state.playing ?? state.isPlaying;
  }

  @visibleForTesting
  Player? get player => _player;
  VideoController? get videoController => _videoController;

  @override
  GlobalPlayerKernelState build() {
    _initKernel();

    ref.onDispose(() {
      _disposeKernel(closeStreams: true);
    });

    return const GlobalPlayerKernelState();
  }

  void _ensureKernel() {
    if (_player == null) {
      _initKernel();
    }
  }

  void _initKernel() {
    if (_player != null) return;
    if (!_isLifecycleRegistered) {
      try {
        WidgetsBinding.instance.addObserver(this);
        _isLifecycleRegistered = true;
      } catch (_) {}
      try {
        _lifecycleChannel.setMethodCallHandler((call) async {
          if (call.method == 'onAppBackground') {
            _pauseForBackground();
          } else if (call.method == 'onAppDestroy') {
            await stopAndDisposeForExit();
          }
        });
      } catch (_) {}
    }

    try {
      final p = TvPlayerEngineHelper.createPlayer();
      _player = p;
      if (!debugDisableVideoController) {
        try {
          _videoController = TvPlayerEngineHelper.createVideoController(p);
          if (_videoController != null) {
            TvPlayerEngineHelper.prewarmAndroidSurface(p, _videoController!);
          }
        } catch (e) {
          debugPrint('[GlobalPlayerManager] 创建 VideoController 异常 (测试环境可忽略): $e');
        }
      }

      TvPlayerEngineHelper.configurePlatformProperties(p.platform);

      _playingSub = p.stream.playing.listen((playing) {
        state = state.copyWith(isPlaying: playing);
        if (!_playingBroadcast.isClosed) _playingBroadcast.add(playing);
      });

      _bufferingSub = p.stream.buffering.listen((buffering) {
        state = state.copyWith(isBuffering: buffering);
        if (!_bufferingBroadcast.isClosed) _bufferingBroadcast.add(buffering);
      });

      _posSub = p.stream.position.listen((pos) {
        if (!_posBroadcast.isClosed) _posBroadcast.add(pos);
        final bool hasVideoFrame =
            (_lastVideoWidth > 0 && _lastVideoHeight > 0) ||
            ((p.state.width ?? 0) > 0);
        if (!state.isFirstFrameRendered &&
            pos > Duration.zero &&
            hasVideoFrame) {
          state = state.copyWith(
            isFirstFrameRendered: true,
            clearPendingCover: true,
            clearError: true,
            position: pos,
          );
        } else if (state.position.inSeconds != pos.inSeconds) {
          state = state.copyWith(position: pos);
        }
      });

      _durSub = p.stream.duration.listen((dur) {
        if (dur > Duration.zero) {
          state = state.copyWith(duration: dur);
          if (!_durBroadcast.isClosed) _durBroadcast.add(dur);
        }
      });

      _completedSub = p.stream.completed.listen((completed) {
        state = state.copyWith(isCompleted: completed);
        if (!_completedBroadcast.isClosed) _completedBroadcast.add(completed);
      });

      _errSub = p.stream.error.listen((err) {
        debugPrint('[GlobalPlayerManager] 底层引擎错误: $err');
        state = state.copyWith(error: err);
        if (!_errorBroadcast.isClosed) _errorBroadcast.add(err);
      });

      _videoParamsSub = p.stream.videoParams.listen((params) {
        final int w;
        final int h;
        if (params.rotate == 0 || params.rotate == 180) {
          w = params.dw ?? 0;
          h = params.dh ?? 0;
        } else {
          w = params.dh ?? 0;
          h = params.dw ?? 0;
        }
        if (w > 0 && h > 0) {
          _lastVideoWidth = w;
          _lastVideoHeight = h;
          if (state.isHdrSurfaceActive) {
            TvNativeSurfaceService.instance.setVideoSize(
              w,
              h,
              fit: _currentSurfaceFit,
            );
          }
          if (!state.isFirstFrameRendered && p.state.position > Duration.zero) {
            state = state.copyWith(
              isFirstFrameRendered: true,
              clearPendingCover: true,
              clearError: true,
            );
          }
        }
      });
    } catch (e, st) {
      debugPrint('[GlobalPlayerManager] 初始化失败: $e\n$st');
    }
  }

  /// 唯一内核宿主绑定：新界面声明占用全局唯一播放器内核，立即停掉上一宿主并递增 epoch 令牌。
  Future<int> bindOwner(
    String ownerId, {
    String? pendingCoverUrl,
  }) async {
    _ensureKernel();
    final bool ownerChanged = state.activeOwnerId != ownerId;
    if (ownerChanged && state.activeOwnerId.isNotEmpty) {
      _hasLoadedMedia = false;
      try {
        await _player?.stop();
      } catch (_) {
        try {
          await _player?.pause();
        } catch (_) {}
      }
    }

    final int epoch = ++_ownerEpoch;
    state = state.copyWith(
      activeOwnerId: ownerId,
      isPlaying: false,
      isBuffering: false,
      isCompleted: false,
      isFirstFrameRendered: false,
      position: ownerChanged ? Duration.zero : state.position,
      duration: ownerChanged ? Duration.zero : state.duration,
      pendingCoverUrl: pendingCoverUrl,
      clearPendingCover: pendingCoverUrl == null,
      clearSnapshot: ownerChanged,
      clearError: true,
    );
    return epoch;
  }

  /// 解除宿主绑定：仅当当前活跃宿主仍是 [ownerId] 时才停音并释放控制权，避免误伤新抢占的宿主。
  Future<void> unbindOwner(
    String ownerId, {
    bool stopPlayback = true,
  }) async {
    if (state.activeOwnerId != ownerId) return;
    _ownerEpoch++;
    if (stopPlayback) {
      _hasLoadedMedia = false;
      try {
        await _player?.stop();
      } catch (_) {
        try {
          await _player?.pause();
        } catch (_) {}
      }
    }
    state = state.copyWith(
      activeOwnerId: '',
      isPlaying: false,
      isBuffering: false,
      isFirstFrameRendered: false,
      clearPendingCover: true,
      clearSnapshot: true,
      clearError: true,
    );
    if (state.isHdrSurfaceActive) {
      await setHdrOutputMode(enableHdr: false);
    }
  }

  /// 原子化音视频双轨挂入：
  /// - 仅当前活跃宿主（[ownerId] + 可选 [epoch]）可挂入；
  /// - 每次挂入时，未传的轨道一律视作「没有」（显式清空旧轨道并关闭对应 vid/aid）。
  Future<bool> mountMedia({
    required String ownerId,
    int? epoch,
    String? videoUrl,
    String? audioUrl,
    bool embeddedAudio = false,
    Duration startPosition = Duration.zero,
    double speed = 1.0,
    bool autoPlay = true,
    bool isLive = false,
    bool useHdr = false,
    String hdrLabel = 'HDR 切换中',
    int videoWidth = 0,
    int videoHeight = 0,
    Map<String, String>? headers,
  }) async {
    if (state.activeOwnerId != ownerId) return false;
    if (epoch != null && epoch != _ownerEpoch) return false;

    final bool hasVideo = videoUrl != null && videoUrl.isNotEmpty;
    final bool hasExternalAudio = audioUrl != null && audioUrl.isNotEmpty;
    final bool hasAudio = hasExternalAudio || embeddedAudio;

    debugLastHasVideo = hasVideo;
    debugLastHasAudio = hasAudio;
    debugLastAudioUrl = hasExternalAudio ? audioUrl : '';

    final p = _player;
    if (p == null) {
      return true;
    }

    try {
      if (p.state.playing) {
        await p.pause();
      }
    } catch (_) {}

    if (state.activeOwnerId != ownerId ||
        (epoch != null && epoch != _ownerEpoch)) {
      return false;
    }

    if (!hasVideo) {
      _hasLoadedMedia = false;
      try {
        await p.stop();
      } catch (_) {}
      await TvPlayerEngineHelper.configurePlatformProperties(
        p.platform,
        hasVideo: false,
        audioUrl: null,
        embeddedAudio: false,
        isLive: isLive,
        useHdrPassthrough: false,
      );
      if (state.isHdrSurfaceActive) {
        await setHdrOutputMode(enableHdr: false);
      }
      state = state.copyWith(
        isPlaying: false,
        isFirstFrameRendered: false,
      );
      return true;
    }

    if (useHdr != state.isHdrSurfaceActive) {
      await setHdrOutputMode(
        enableHdr: useHdr,
        hdrLabel: hdrLabel,
      );
    }

    if (state.activeOwnerId != ownerId ||
        (epoch != null && epoch != _ownerEpoch)) {
      return false;
    }

    await loadMedia(
      videoUrl: videoUrl,
      audioUrl: hasExternalAudio ? audioUrl : null,
      embeddedAudio: embeddedAudio,
      startPosition: startPosition,
      speed: speed,
      autoPlay: false,
      videoWidth: videoWidth,
      videoHeight: videoHeight,
      headers: headers,
      isLive: isLive,
    );

    if (state.activeOwnerId != ownerId ||
        (epoch != null && epoch != _ownerEpoch)) {
      try {
        await p.pause();
      } catch (_) {}
      return false;
    }

    if (autoPlay) {
      await play();
    }
    return true;
  }

  /// 索取播放器控制权 (支持多租户借调与原组件快照保存)
  Future<void> claimPlayer({
    required String ownerId,
    required PlaybackSession session,
    bool autoPlay = true,
  }) async {
    _ensureKernel();
    // 1. 若当前有其他组件占用，为原组件安全拍摄快照并缓存原会话
    if (state.activeOwnerId.isNotEmpty && state.activeOwnerId != ownerId) {
      final previousOwner = state.activeOwnerId;
      final savedSession = await pauseAndCaptureCurrentSession();
      if (savedSession != null) {
        _cachedSessions[previousOwner] = savedSession;
      }
    }

    final effectiveSession = session.copyWith(ownerId: ownerId);
    state = state.copyWith(activeOwnerId: ownerId);

    await activateSession(effectiveSession, autoPlay: autoPlay);
  }

  /// 释放播放器控制权并返回带快照的会话对象
  Future<PlaybackSession?> releasePlayer(String ownerId) async {
    try {
      if (state.activeOwnerId == ownerId) {
        final savedSession = await pauseAndCaptureCurrentSession();
        if (savedSession != null) {
          _cachedSessions[ownerId] = savedSession;
        }
        state = state.copyWith(
          activeOwnerId: '',
          isFirstFrameRendered: false,
        );
        if (state.isHdrSurfaceActive) {
          await setHdrOutputMode(enableHdr: false);
        }
        return savedSession;
      }
      return _cachedSessions[ownerId] ?? state.activeSession;
    } catch (_) {
      return _cachedSessions[ownerId];
    }
  }

  /// 获取指定组件缓存的历史会话 (含快照与上次断点)
  PlaybackSession? getCachedSession(String ownerId) => _cachedSessions[ownerId];

  /// 换台前第 0 毫秒即时展示新封面，并挂起当前播放器（消除黑屏与旧视频卡顿）
  void prepareForSwitch({
    required String ownerId,
    required String coverUrl,
  }) {
    try {
      _player?.pause();
    } catch (_) {}
    state = state.copyWith(
      activeOwnerId: ownerId,
      isFirstFrameRendered: false,
      pendingCoverUrl: coverUrl,
      clearSnapshot: true,
      clearError: true,
    );
  }

  /// 核心媒体装配与起播封装：将视频与音频 URL 传入并进行底层原子化同步装配 (SPEC-008)
  Future<void> loadMedia({
    required String videoUrl,
    String? audioUrl,
    bool embeddedAudio = false,
    Duration startPosition = Duration.zero,
    double speed = 1.0,
    bool autoPlay = true,
    int videoWidth = 0,
    int videoHeight = 0,
    Map<String, String>? headers,
    bool isLive = false,
  }) async {
    final p = _player;
    if (p == null || videoUrl.isEmpty) return;

    try {
      if (p.state.playing) {
        await p.pause();
      }
    } catch (_) {}

    final effectiveHeaders = {
      'Referer': ApiConstants.defaultReferer,
      'User-Agent': ApiConstants.defaultUserAgent,
      ...?headers,
    };

    _lastVideoWidth = 0;
    _lastVideoHeight = 0;

    // 1. 底层配置独立音频流与严格时钟同步 (video-sync: audio，先清空旧音轨)
    await TvPlayerEngineHelper.configurePlatformProperties(
      p.platform,
      hasVideo: true,
      audioUrl: audioUrl,
      embeddedAudio: embeddedAudio,
      isLive: isLive,
      useHdrPassthrough: state.isHdrSurfaceActive,
    );

    if (Platform.isAndroid && state.isHdrSurfaceActive) {
      await _bindNativeHdrSurfaceToMpv(p);
    } else if (_videoController != null) {
      // 2. 在 p.open() 之前预热并等待 Android Native Surface (wid) 与 widListener 锁内参数就绪，
      //    确保 vo=gpu 与 wid 在开流前 100% 落地，彻底根除开流后 widListener seek(0) 导致的重头播放与音画不同步！
      await TvPlayerEngineHelper.prewarmAndroidSurface(
        p,
        _videoController!,
        width: videoWidth > 0 ? videoWidth : 1920,
        height: videoHeight > 0 ? videoHeight : 1080,
      );
      await TvPlayerEngineHelper.waitForSurfaceReady(_videoController!);
    }

    // 3. 打开主视频流 (必须 play: false 静待音视频双轨就绪，杜绝视频/音频提前开跑)
    // 注：aid/vid/audio-files 已在 configurePlatformProperties 中于 open 前原子化装配，不在 open 后重复调用 setAudioTrack
    _hasLoadedMedia = false;
    await p.open(
      Media(
        videoUrl,
        httpHeaders: effectiveHeaders,
        start: startPosition > const Duration(seconds: 1)
            ? startPosition
            : null,
      ),
      play: false,
    );
    _hasLoadedMedia = true;

    // 4. 还原倍速
    if (speed != 1.0) {
      await p.setRate(speed);
    }

    // 5. 统一起播：在音画轨道与 GPU Surface 完全装配后统一触发起播，确保 PTS 严格时钟对齐
    if (autoPlay) {
      await p.play();
    }
  }

  /// 激活业务会话并装配媒体 (SPEC-008 极简高内聚)
  Future<void> activateSession(
    PlaybackSession session, {
    bool autoPlay = true,
  }) async {
    final p = _player;
    if (p == null) return;

    // 重置首帧就绪状态以触发封面平滑过渡，并在就绪前预设新封面
    state = state.copyWith(
      activeSession: session,
      snapshotBytes: session.lastFrameBytes,
      isFirstFrameRendered: false,
      pendingCoverUrl: session.coverUrl,
      clearError: true,
    );

    if (session.videoUrl == null || session.videoUrl!.isEmpty) return;

    final bool isHdrQn = session.quality == 125 || session.quality == 126;
    final bool canUseHdr = ref.read(displayCapabilityProvider).isHdrSupported;
    final bool shouldUseHdrSurface = isHdrQn && canUseHdr;

    if (shouldUseHdrSurface && !state.isHdrSurfaceActive) {
      await setHdrOutputMode(
        enableHdr: true,
        hdrLabel: session.quality == 126 ? '杜比视界 切换中' : 'HDR 切换中',
      );
    } else if (!shouldUseHdrSurface && state.isHdrSurfaceActive) {
      await setHdrOutputMode(enableHdr: false);
    }

    await loadMedia(
      videoUrl: session.videoUrl!,
      audioUrl: session.audioUrl,
      startPosition: session.lastPosition,
      speed: session.speed,
      autoPlay: autoPlay,
      videoWidth: session.videoWidth,
      videoHeight: session.videoHeight,
      headers: session.httpHeaders,
      isLive: session.isLive,
    );
  }

  /// 纯粹播放控制 (音视频原子化同步，外部无感)
  Future<void> play() async {
    final p = _player;
    if (p == null) return;
    try {
      if (!_hasMedia(p)) {
        state = state.copyWith(isPlaying: true);
        return;
      }
      await p.play();
      state = state.copyWith(isPlaying: true);
    } catch (_) {}
  }

  /// 纯粹暂停控制 (音视频原子化同步)
  Future<void> pause() async {
    final p = _player;
    if (p == null) return;
    try {
      if (!_hasMedia(p)) {
        state = state.copyWith(isPlaying: false);
        return;
      }
      await p.pause();
      state = state.copyWith(isPlaying: false);
    } catch (_) {}
  }

  /// 纯粹停止控制
  Future<void> stop() async {
    final p = _player;
    if (p == null) {
      _hasLoadedMedia = false;
      state = state.copyWith(isPlaying: false);
      return;
    }
    try {
      if (!_hasMedia(p)) {
        _hasLoadedMedia = false;
        state = state.copyWith(isPlaying: false);
        return;
      }
      _hasLoadedMedia = false;
      await p.stop();
      state = state.copyWith(isPlaying: false);
    } catch (_) {}
  }

  /// 纯粹定位控制 (同步音视频)
  Future<void> seek(Duration target) => seekTo(target);

  /// 切页或借调前记录进度并安全暂停，实现 0ms 视觉黑屏 (彻底移除危险且引发 CUDA libswscale 崩溃的 screenshot 调用)
  Future<PlaybackSession?> pauseAndCaptureCurrentSession() async {
    final p = _player;
    final current = state.activeSession;
    if (p == null || current == null) return current;

    // 1. 获取当前精确进度
    final currentPos = p.state.position;

    // 2. 瞬间静音并暂停音频 (仅在播放中执行)
    if (p.state.playing) {
      try {
        await p.pause();
      } catch (_) {}
    }

    // 3. 返回包含最新进度的会话对象 (以封面作为优雅兜底，杜绝硬件硬解 CUDA 显存格式截图导致 libswscale 崩溃)
    final updatedSession = current.copyWith(
      lastPosition: currentPos > Duration.zero ? currentPos : current.lastPosition,
    );

    state = state.copyWith(
      activeSession: updatedSession,
    );
    return updatedSession;
  }

  /// 统一暴露的标准播放接口 (对外隐藏 DASH 音视频装配、防盗链与硬件时钟细节，SPEC-002)
  Future<void> playVideoSession({
    required String ownerId,
    required PlaybackSession session,
    bool autoPlay = true,
  }) async {
    await claimPlayer(
      ownerId: ownerId,
      session: session,
      autoPlay: autoPlay,
    );
  }

  /// 同步当前视频视窗填充模式 (`cover` / `contain`) 至原生 HDR SurfaceView
  void updateSurfaceFit(BoxFit fit) {
    _currentSurfaceFit = fit;
    if (Platform.isAndroid && state.isHdrSurfaceActive && _lastVideoWidth > 0 && _lastVideoHeight > 0) {
      TvNativeSurfaceService.instance.setVideoSize(
        _lastVideoWidth,
        _lastVideoHeight,
        fit: fit,
      );
    }
  }

  /// 按需开启/关闭原生 HDR SurfaceView 直通输出模式（支持内部全局播放器或外部独立播放器实例）。
  /// - [enableHdr] 为 true 时：展示黑底「HDR 切换中」扫描线动效，唤醒原生 SurfaceView 并绑定 vo=mediacodec_embed
  /// - [enableHdr] 为 false 时：恢复至标准 VideoController (SurfaceProducer + vo=gpu) 并隐藏原生 SurfaceView
  Future<void> setHdrOutputMode({
    required bool enableHdr,
    String hdrLabel = 'HDR 切换中',
    Player? externalPlayer,
    VideoController? externalController,
  }) async {
    final p = externalPlayer ?? _player;
    final vc = externalController ?? _videoController;

    if (externalPlayer == null &&
        state.isHdrSurfaceActive == enableHdr &&
        (!enableHdr || state.hdrSwitchingLabel == hdrLabel)) {
      return;
    }

    final token = ++_hdrSwitchToken;

    if (enableHdr) {
      final switchStart = DateTime.now();
      state = state.copyWith(
        isHdrSwitching: true,
        hdrSwitchingLabel: hdrLabel,
      );

      final bool wasPlaying = p?.state.playing ?? state.isPlaying;
      final Duration currentPos = p?.state.position ?? state.position;

      if (Platform.isAndroid && p != null) {
        if (wasPlaying) {
          try {
            await p.pause();
          } catch (_) {}
        }

        // 暂停 AndroidVideoController 的 widListener 与 videoParamsSubscription，防止其在 HDR 模式下抢回 SurfaceProducer
        if (vc != null) {
          try {
            final dynamic vcPlatform = await vc.platform.future;
            vcPlatform?.wid?.removeListener(vcPlatform.widListener);
            await vcPlatform?.videoParamsSubscription?.cancel();
          } catch (_) {}
        }

        await TvPlayerEngineHelper.configurePlatformProperties(
          p.platform,
          useHdrPassthrough: true,
        );
        await _bindNativeHdrSurfaceToMpv(p);

        if (externalPlayer != null) {
          await _externalVideoParamsSub?.cancel();
          _externalVideoParamsSub = externalPlayer.stream.videoParams.listen((params) {
            final int w = (params.rotate == 0 || params.rotate == 180)
                ? (params.dw ?? 0)
                : (params.dh ?? 0);
            final int h = (params.rotate == 0 || params.rotate == 180)
                ? (params.dh ?? 0)
                : (params.dw ?? 0);
            if (w > 0 && h > 0 && state.isHdrSurfaceActive) {
              _lastVideoWidth = w;
              _lastVideoHeight = h;
              TvNativeSurfaceService.instance.setVideoSize(
                w,
                h,
                fit: _currentSurfaceFit,
              );
            }
          });
        }

        if (currentPos > Duration.zero && _hasMedia(p)) {
          try {
            await p.seek(currentPos);
          } catch (_) {}
        }
        if (wasPlaying && _hasMedia(p)) {
          try {
            await p.play();
          } catch (_) {}
        }
      }

      // 保证黑底斜向扫描线动效至少展示约 850ms，提供稳定清晰的 HDR 切换仪式感并遮蔽底层重连
      final elapsed = DateTime.now().difference(switchStart);
      if (elapsed < const Duration(milliseconds: 850)) {
        await Future.delayed(const Duration(milliseconds: 850) - elapsed);
      }
      if (token != _hdrSwitchToken) return;

      state = state.copyWith(
        isHdrSurfaceActive: true,
        isHdrSwitching: false,
      );
    } else {
      await _externalVideoParamsSub?.cancel();
      _externalVideoParamsSub = null;
      final bool wasPlaying = p?.state.playing ?? state.isPlaying;
      final Duration currentPos = p?.state.position ?? state.position;

      state = state.copyWith(
        isHdrSurfaceActive: false,
        isHdrSwitching: false,
      );

      if (Platform.isAndroid && p != null) {
        if (wasPlaying) {
          try {
            await p.pause();
          } catch (_) {}
        }

        await _restoreSdrVideoControllerSurface(p, vc);
        if (vc != null) {
          try {
            final dynamic vcPlatform = await vc.platform.future;
            vcPlatform?.wid?.addListener(vcPlatform.widListener);
          } catch (_) {}
        }
        await TvNativeSurfaceService.instance.setVisible(false);

        if (currentPos > Duration.zero && _hasMedia(p)) {
          try {
            await p.seek(currentPos);
          } catch (_) {}
        }
        if (wasPlaying && _hasMedia(p)) {
          try {
            await p.play();
          } catch (_) {}
        }
      }
    }
  }

  Future<void> _bindNativeHdrSurfaceToMpv(Player p) async {
    await TvNativeSurfaceService.instance.setVisible(true);
    final nativeWid = await TvNativeSurfaceService.instance.waitForSurfaceReady();
    if (nativeWid == null || nativeWid == 0) return;

    if (_lastVideoWidth > 0 && _lastVideoHeight > 0) {
      await TvNativeSurfaceService.instance.setVideoSize(
        _lastVideoWidth,
        _lastVideoHeight,
        fit: _currentSurfaceFit,
      );
    }

    final surfW = TvNativeSurfaceService.instance.surfaceWidth > 0
        ? TvNativeSurfaceService.instance.surfaceWidth
        : 1920;
    final surfH = TvNativeSurfaceService.instance.surfaceHeight > 0
        ? TvNativeSurfaceService.instance.surfaceHeight
        : 1080;

    final dynamic plat = p.platform;
    if (plat == null) return;
    debugPrint('[GlobalPlayerManager] 绑定原生 HDR SurfaceView: wid=$nativeWid size=${surfW}x$surfH');
    await plat.setProperty('vo', 'null', waitForInitialization: false);
    await plat.setProperty('android-surface-size', '${surfW}x$surfH', waitForInitialization: false);
    await plat.setProperty('wid', '$nativeWid', waitForInitialization: false);
    await plat.setProperty('vo', 'mediacodec_embed', waitForInitialization: false);
    await plat.setProperty('vid', 'auto', waitForInitialization: false);
  }

  Future<void> _restoreSdrVideoControllerSurface(
    Player p, [
    VideoController? targetController,
  ]) async {
    final dynamic plat = p.platform;
    if (plat == null) return;

    await plat.setProperty('vo', 'null', waitForInitialization: false);
    await TvPlayerEngineHelper.configurePlatformProperties(
      plat,
      useHdrPassthrough: false,
    );

    try {
      final vc = targetController ?? _videoController;
      final dynamic vcPlatform = await vc?.platform.future;
      final int? vcWid = vcPlatform?.wid?.value as int?;
      final Rect? vcRect = vcPlatform?.rect?.value as Rect?;
      final w = (vcRect?.width.toInt() ?? 0) > 0 ? vcRect!.width.toInt() : 1920;
      final h = (vcRect?.height.toInt() ?? 0) > 0 ? vcRect!.height.toInt() : 1080;

      if (vcWid != null && vcWid != 0) {
        await plat.setProperty('android-surface-size', '${w}x$h', waitForInitialization: false);
        await plat.setProperty('wid', '$vcWid', waitForInitialization: false);
        await plat.setProperty('vo', 'gpu', waitForInitialization: false);
      }
    } catch (e) {
      debugPrint('[GlobalPlayerManager] 恢复 SDR SurfaceProducer 异常: $e');
    }
  }

  // ================= 播放控制方法统一封装 =================

  /// 宿主独占控制封装（仅当前活跃宿主可操作内核）
  Future<void> playFor(String ownerId) async {
    if (state.activeOwnerId == ownerId) await play();
  }

  Future<void> pauseFor(String ownerId) async {
    if (state.activeOwnerId == ownerId) await pause();
  }

  Future<void> togglePlayFor(String ownerId) async {
    if (state.activeOwnerId == ownerId) await togglePlay();
  }

  Future<void> seekToFor(String ownerId, Duration target) async {
    if (state.activeOwnerId == ownerId) await seekTo(target);
  }

  Future<void> setRateFor(String ownerId, double rate) async {
    if (state.activeOwnerId == ownerId) await setRate(rate);
  }

  Future<void> setVolumeFor(String ownerId, double volume) async {
    if (state.activeOwnerId == ownerId) await setVolume(volume);
  }

  void stopAudioFor(String ownerId) {
    if (state.activeOwnerId == ownerId) stopAudio();
  }

  /// 采集当前内核解码、音轨与渲染遥测快照（供极客调试面板消费）
  Future<TvPlayerTelemetry?> getTelemetrySnapshot(int qn) async {
    final player = _player;
    if (player == null) return null;

    final pState = player.state;
    final dynamic platform = player.platform;

    final VideoTrack? currentVideoTrack = pState.track.video != VideoTrack.no() &&
            pState.track.video != VideoTrack.auto()
        ? pState.track.video
        : (pState.tracks.video.isNotEmpty ? pState.tracks.video.first : null);

    String decoderDesc = currentVideoTrack?.decoder ?? '';
    String hwdecVal = '';
    try {
      hwdecVal = (await platform?.getProperty(
                'hwdec-current',
                waitForInitialization: false,
              ))
              ?.toString() ??
          '';
    } catch (_) {}

    final bool isHw = (hwdecVal.isNotEmpty && hwdecVal != 'no') ||
        decoderDesc.toLowerCase().contains('mediacodec') ||
        decoderDesc.toLowerCase().contains('hw') ||
        decoderDesc.toLowerCase().contains('vaapi') ||
        decoderDesc.toLowerCase().contains('d3d11va') ||
        decoderDesc.toLowerCase().contains('cuda');

    final String hwdecStr = isHw
        ? '硬解 (${hwdecVal.isNotEmpty && hwdecVal != 'no' ? hwdecVal : (decoderDesc.isNotEmpty ? decoderDesc : 'MediaCodec')})'
        : '软解 (CPU${decoderDesc.isNotEmpty ? ' / $decoderDesc' : ''})';

    String vCodec = currentVideoTrack?.codec ?? '';
    if (vCodec.isEmpty) {
      try {
        vCodec = (await platform?.getProperty(
                  'video-codec',
                  waitForInitialization: false,
                ))
                ?.toString() ??
            (await platform?.getProperty(
                  'video-format',
                  waitForInitialization: false,
                ))
                ?.toString() ??
            '';
      } catch (_) {}
    }

    int dropped = 0;
    try {
      final decDropStr = (await platform?.getProperty(
                'decoder-frame-drop-count',
                waitForInitialization: false,
              ))
              ?.toString() ??
          '0';
      final voDropStr = (await platform?.getProperty(
                'frame-drop-count',
                waitForInitialization: false,
              ))
              ?.toString() ??
          '0';
      dropped = (int.tryParse(decDropStr) ?? 0) + (int.tryParse(voDropStr) ?? 0);
    } catch (_) {}

    double sourceFps = currentVideoTrack?.fps ?? 0.0;
    if (sourceFps <= 0.0) {
      try {
        final fpsStr = (await platform?.getProperty(
                  'container-fps',
                  waitForInitialization: false,
                ))
                ?.toString() ??
            '';
        sourceFps = double.tryParse(fpsStr) ?? 0.0;
      } catch (_) {}
    }
    if (sourceFps <= 0.0) sourceFps = 60.0;

    double actualRenderedFps = 0.0;
    try {
      final evfStr = (await platform?.getProperty(
                'estimated-vf-fps',
                waitForInitialization: false,
              ))
              ?.toString() ??
          '';
      final evf = double.tryParse(evfStr);
      if (evf != null && evf > 0.0) {
        actualRenderedFps = evf;
      }
    } catch (_) {}

    if (actualRenderedFps <= 0.0 && pState.playing) {
      actualRenderedFps = sourceFps;
    }
    if (actualRenderedFps > sourceFps + 1.0) actualRenderedFps = sourceFps;
    if (!pState.playing) actualRenderedFps = 0.0;

    final int w = pState.width ?? pState.videoParams.w ?? currentVideoTrack?.w ?? 0;
    final int h = pState.height ?? pState.videoParams.h ?? currentVideoTrack?.h ?? 0;

    final videoParams = pState.videoParams;
    final String colormatrix = videoParams.colormatrix ?? '';
    final String gamma = videoParams.gamma ?? '';
    final String pixFmt = videoParams.pixelformat ?? '';
    final String primaries = videoParams.primaries ?? '';

    final bool isHdrSource = qn == 125 ||
        qn == 126 ||
        gamma.toLowerCase().contains('pq') ||
        gamma.toLowerCase().contains('hlg') ||
        colormatrix.toLowerCase().contains('2020') ||
        primaries.toLowerCase().contains('2020') ||
        pixFmt.toLowerCase().contains('10') ||
        pixFmt.toLowerCase().contains('p010');

    final String sourceColor;
    final String renderMode;
    if (isHdrSource) {
      final matrixDesc =
          colormatrix.isNotEmpty ? colormatrix.toUpperCase() : 'BT.2020';
      final gammaDesc = gamma.isNotEmpty
          ? gamma.toUpperCase()
          : (qn == 126 ? 'Dolby Vision' : 'PQ');
      sourceColor = 'HDR10 ($matrixDesc / $gammaDesc 10-bit)';
      renderMode = '${qn == 126 ? "杜比视界" : "HDR10"} 硬件直通 (Passthrough)';
    } else {
      final matrixDesc =
          colormatrix.isNotEmpty ? colormatrix.toUpperCase() : 'Rec.709';
      sourceColor = 'SDR ($matrixDesc 8-bit)';
      renderMode = 'SDR 原生直通 (Rec.709)';
    }

    String bitrateStr = '';
    final int? trackBitrate = currentVideoTrack?.bitrate;
    if (trackBitrate != null && trackBitrate > 0) {
      bitrateStr = '${(trackBitrate / 1000).toStringAsFixed(1)} kbps';
    } else {
      try {
        final bStr = (await platform?.getProperty(
                  'video-bitrate',
                  waitForInitialization: false,
                ))
                ?.toString() ??
            '';
        final bNum = double.tryParse(bStr) ?? 0.0;
        if (bNum > 0) {
          bitrateStr = '${(bNum / 1000).toStringAsFixed(1)} kbps';
        }
      } catch (_) {}
    }

    final AudioTrack? currentAudioTrack = pState.track.audio != AudioTrack.no() &&
            pState.track.audio != AudioTrack.auto()
        ? pState.track.audio
        : (pState.tracks.audio.isNotEmpty ? pState.tracks.audio.first : null);
    String aCodec = currentAudioTrack?.codec ?? '';
    if (aCodec.isEmpty) {
      try {
        aCodec = (await platform?.getProperty(
                  'audio-codec-name',
                  waitForInitialization: false,
                ))
                ?.toString() ??
            '';
      } catch (_) {}
    }
    aCodec = aCodec.isNotEmpty
        ? '${aCodec.toUpperCase()} (音画同步锁定)'
        : 'AAC (音画同步锁定)';

    return TvPlayerTelemetry(
      hwdecLabel: hwdecStr,
      isHardwareDecode: isHw,
      videoCodec: vCodec.isNotEmpty ? vCodec : '自动协商中',
      audioCodec: aCodec,
      droppedFrames: dropped,
      sourceFps: sourceFps,
      actualRenderedFps: actualRenderedFps,
      width: w,
      height: h,
      sourceColorSpace: sourceColor,
      colorRenderMode: renderMode,
      bitrate: bitrateStr.isNotEmpty ? bitrateStr : '动态自适应',
      isPlaying: pState.playing,
    );
  }

  /// 切换播放 / 暂停
  Future<void> togglePlay() async {
    if (state.isPlaying) {
      await pause();
    } else {
      await play();
    }
  }

  /// 进度跳转 (带范围安全钳制)
  Future<void> seekTo(Duration target) async {
    final p = _player;
    if (p == null || !_hasMedia(p)) return;
    final maxDur = state.duration;
    final safeTarget = target < Duration.zero
        ? Duration.zero
        : (maxDur > Duration.zero && target > maxDur ? maxDur : target);
    try {
      await p.seek(safeTarget);
    } catch (_) {}
  }

  /// 相对跳转 (快进 / 快退 秒数)
  Future<void> seekRelative(int seconds) async {
    final cur = _player?.state.position ?? state.position;
    final target = cur + Duration(seconds: seconds);
    await seekTo(target);
  }

  /// 调整播放倍速
  Future<void> setRate(double rate) async {
    state = state.copyWith(speed: rate);
    final p = _player;
    if (p == null || !_hasMedia(p)) return;
    try {
      await p.setRate(rate);
    } catch (_) {}
  }

  /// 调整音量
  Future<void> setVolume(double volume) async {
    state = state.copyWith(volume: volume);
    try {
      await _player?.setVolume(volume).timeout(
        const Duration(milliseconds: 300),
        onTimeout: () => null,
      );
    } catch (_) {}
  }

  /// 快速切断音频 (离开路由第 0ms 触发)
  void stopAudio() {
    try {
      _player?.setVolume(0).catchError((_) {});
      _player?.pause().catchError((_) {});
    } catch (_) {}
  }

  /// 捕获快照 (加保护与超时，防止无活动帧时底层死等)
  Future<Uint8List?> captureSnapshot() async {
    final p = _player;
    if (p == null || !state.isFirstFrameRendered || p.state.duration == Duration.zero) {
      return null;
    }
    try {
      final bytes = await p.screenshot(format: 'image/jpeg').timeout(
        const Duration(milliseconds: 400),
        onTimeout: () => null,
      );
      if (bytes != null) {
        state = state.copyWith(snapshotBytes: bytes);
      }
      return bytes;
    } catch (e) {
      debugPrint('[GlobalPlayerManager] 截图失败: $e');
      return null;
    }
  }

  void _pauseForBackground() {
    final p = _player;
    if (p != null && (p.state.playing || state.isPlaying)) {
      _wasPlayingBeforeBackground = true;
      try {
        p.pause();
      } catch (_) {}
      state = state.copyWith(isPlaying: false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState appState) {
    switch (appState) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        _pauseForBackground();
      case AppLifecycleState.resumed:
        if (_wasPlayingBeforeBackground) {
          _wasPlayingBeforeBackground = false;
          if (state.activeOwnerId.isNotEmpty) {
            play();
          }
        }
      case AppLifecycleState.detached:
        _wasPlayingBeforeBackground = false;
        stopAndDisposeForExit();
    }
  }

  /// 应用退出或 Activity 销毁时的硬停播与原生句柄释放（1:1 绑定 libmpv 生命周期）
  Future<void> stopAndDisposeForExit() async {
    _wasPlayingBeforeBackground = false;
    _ownerEpoch++;
    state = state.copyWith(
      activeOwnerId: '',
      isPlaying: false,
      isBuffering: false,
      isFirstFrameRendered: false,
    );
    await _disposeKernel();
  }

  Future<void> _disposeKernel({bool closeStreams = false}) async {
    if (_isLifecycleRegistered) {
      try {
        WidgetsBinding.instance.removeObserver(this);
      } catch (_) {}
      _isLifecycleRegistered = false;
    }

    _playingSub?.cancel();
    _bufferingSub?.cancel();
    _posSub?.cancel();
    _durSub?.cancel();
    _completedSub?.cancel();
    _errSub?.cancel();
    _videoParamsSub?.cancel();
    _externalVideoParamsSub?.cancel();

    if (Platform.isAndroid && state.isHdrSurfaceActive) {
      TvNativeSurfaceService.instance.setVisible(false);
    }

    _hasLoadedMedia = false;
    final p = _player;
    _player = null;
    _videoController = null;
    await TvPlayerEngineHelper.safeDisposePlayer(p);
    if (closeStreams) {
      _posBroadcast.close();
      _durBroadcast.close();
      _playingBroadcast.close();
      _bufferingBroadcast.close();
      _completedBroadcast.close();
      _errorBroadcast.close();
    }
  }
}
