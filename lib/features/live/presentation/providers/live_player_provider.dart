import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/player/global_player_manager.dart';
import '../../data/models/live_room_item_model.dart';
import '../../data/repositories/live_repository.dart';
import 'live_player_state.dart';

/// TV 直播播放器状态机 (绑定全局唯一播放器内核)
class LivePlayerNotifier extends Notifier<LivePlayerState> {
  final int roomId;

  Timer? _hideControlsTimer;
  Timer? _failoverTimer;
  bool _isDisposed = false;
  List<String> _candidateUrls = const [];
  int _candidateIndex = 0;
  int _currentQn = 10000;
  List<LiveQualityOption> _qualities = const [];

  int get currentQn => _currentQn;
  List<LiveQualityOption> get qualities => _qualities;

  StreamSubscription<bool>? _playingSub;
  StreamSubscription<bool>? _bufferingSub;
  StreamSubscription<String>? _errorSub;

  late final LiveRepository _repository;

  LivePlayerNotifier(this.roomId);

  String get _ownerId => 'live:$roomId';
  GlobalPlayerManager get _kernel =>
      ref.read(globalPlayerManagerProvider.notifier);

  void pause() => _kernel.pauseFor(_ownerId);

  @override
  LivePlayerState build() {
    _isDisposed = false;
    _repository = ref.read(liveRepositoryProvider);

    ref.onDispose(() {
      _stopAndDispose();
    });

    Future.microtask(() => _initLive(roomId));

    return LivePlayerState(roomId: roomId);
  }

  void _cancelSubscriptions() {
    _playingSub?.cancel();
    _bufferingSub?.cancel();
    _errorSub?.cancel();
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

  void _stopAndDispose() {
    if (_isDisposed) return;
    _isDisposed = true;

    _hideControlsTimer?.cancel();
    _failoverTimer?.cancel();
    _cancelSubscriptions();

    Future.microtask(() {
      try {
        if (ref.mounted) {
          _kernel.unbindOwner(_ownerId);
        }
      } catch (e) {
        debugPrint('[LivePlayer] 销毁解绑内核异常: $e');
      }
    });
  }

  /// 绑定初始传入的房间元数据
  void setInitialRoomMeta(LiveRoomItemModel? room) {
    if (room != null && !_isDisposed && ref.mounted) {
      state = state.copyWith(
        title: room.title,
        uname: room.uname,
        cover: room.cover,
        onlineCount: room.online > 0 ? '${room.online}' : '',
      );
    }
  }

  /// 初始化直播流并起播（支持多 CDN / 多协议自动故障转移）
  Future<void> _initLive(int roomId, {int? qn}) async {
    _failoverTimer?.cancel();
    state = state.copyWith(isLoading: true, error: null);

    try {
      final info = await _repository.fetchLivePlayInfo(roomId, qn: qn);
      if (_isDisposed) return;

      _candidateUrls = info.urls;
      _candidateIndex = 0;
      _currentQn = info.currentQn;
      if (info.qualities.isNotEmpty) {
        _qualities = info.qualities;
      }
      await _mountCurrentCandidate();
    } catch (e) {
      if (_isDisposed) return;
      debugPrint('[LivePlayer] 加载直播流异常: $e');
      state = state.copyWith(
        isLoading: false,
        error: '直播流加载失败: $e',
      );
    }
  }

  /// 切换直播清晰度
  Future<void> changeQuality(int targetQn) async {
    if (_isDisposed || targetQn == _currentQn) return;
    await _initLive(roomId, qn: targetQn);
  }

  Future<void> _mountCurrentCandidate() async {
    if (_isDisposed || _candidateIndex >= _candidateUrls.length) return;
    final playUrl = _candidateUrls[_candidateIndex];
    state = state.copyWith(
      streamUrl: playUrl,
      isLoading: true,
      error: null,
    );
    await _setupController(playUrl);
  }

  void _tryNextCandidate(String reason) {
    if (_isDisposed || !ref.mounted) return;
    _failoverTimer?.cancel();
    if (_candidateIndex + 1 < _candidateUrls.length) {
      _candidateIndex++;
      debugPrint(
        '[LivePlayer] 切换备用直播线路 (${_candidateIndex + 1}/${_candidateUrls.length})，原因: $reason',
      );
      _mountCurrentCandidate();
      return;
    }
    state = state.copyWith(
      isLoading: false,
      isBuffering: false,
      isPlaying: false,
      error: '直播流暂不可用 ($reason)',
    );
  }

  Future<void> _setupController(String playUrl) async {
    if (_isDisposed) return;

    _cancelSubscriptions();
    _failoverTimer?.cancel();

    try {
      final epoch = await _kernel.bindOwner(_ownerId);
      if (_isDisposed) return;

      _playingSub = _kernel.playingStreamFor(_ownerId).listen((isPlaying) {
        if (!_isDisposed && ref.mounted) {
          if (isPlaying) {
            _failoverTimer?.cancel();
          }
          state = state.copyWith(
            isPlaying: isPlaying,
            isLoading: isPlaying ? false : state.isLoading,
          );
        }
      });

      _bufferingSub = _kernel.bufferingStreamFor(_ownerId).listen((isBuffering) {
        if (!_isDisposed && ref.mounted) {
          state = state.copyWith(isBuffering: isBuffering);
        }
      });

      _errorSub = _kernel.errorStreamFor(_ownerId).listen((err) {
        debugPrint('[LivePlayer] 播放器底层错误: $err');
        _tryNextCandidate(err);
      });

      // 单条线路 7 秒内未起播则自动切换下一条备用线路，避免无限转圈
      _failoverTimer = Timer(const Duration(seconds: 7), () {
        if (!_isDisposed && ref.mounted && !state.isPlaying) {
          _tryNextCandidate('起播超时');
        }
      });

      await _kernel.setVolumeFor(_ownerId, 100.0);
      final mounted = await _kernel.mountMedia(
        ownerId: _ownerId,
        epoch: epoch,
        videoUrl: playUrl,
        audioUrl: null,
        embeddedAudio: true,
        autoPlay: true,
        isLive: true,
        useHdr: false,
        headers: {
          'Referer': 'https://live.bilibili.com',
          'User-Agent': ApiConstants.defaultUserAgent,
        },
      );
      if (!mounted || _isDisposed) return;

      if (!_isDisposed && ref.mounted) {
        state = state.copyWith(
          isLoading: false,
          error: null,
        );
        _resetHideControlsTimer();
      }
    } catch (e) {
      if (_isDisposed) return;
      debugPrint('[LivePlayer] 初始化直播引擎异常: $e');
      _tryNextCandidate('$e');
    }
  }

  void togglePlay() {
    _kernel.togglePlayFor(_ownerId);
    _resetHideControlsTimer();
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
    state = state.copyWith(showControls: false);
  }

  void _resetHideControlsTimer() {
    _hideControlsTimer?.cancel();
    if (!state.showControls) return;
    _hideControlsTimer = Timer(const Duration(seconds: 5), () {
      if (!_isDisposed && ref.mounted && state.showControls) {
        state = state.copyWith(showControls: false);
      }
    });
  }

  Future<void> retry() async {
    await _initLive(roomId);
  }
}

/// Live Player Provider (基于 roomId autoDispose)
final livePlayerProvider = NotifierProvider.autoDispose
    .family<LivePlayerNotifier, LivePlayerState, int>(
  LivePlayerNotifier.new,
);
