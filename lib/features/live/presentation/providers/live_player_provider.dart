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
  bool _isDisposed = false;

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
    _cancelSubscriptions();

    Future.microtask(() {
      try {
        if (ref.mounted) {
          _kernel.unbindOwner(_ownerId);
        }
      } catch (_) {}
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

  /// 初始化直播流并起播
  Future<void> _initLive(int roomId) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final playUrl = await _repository.fetchLivePlayUrl(roomId);
      if (_isDisposed) return;

      state = state.copyWith(streamUrl: playUrl);

      await _setupController(playUrl);
    } catch (e) {
      if (_isDisposed) return;
      debugPrint('[LivePlayer] 加载直播流异常: $e');
      state = state.copyWith(
        isLoading: false,
        error: '直播流加载失败: $e',
      );
    }
  }

  Future<void> _setupController(String playUrl) async {
    if (_isDisposed) return;

    _cancelSubscriptions();

    try {
      final epoch = await _kernel.bindOwner(_ownerId);
      if (_isDisposed) return;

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

      _errorSub = _kernel.errorStreamFor(_ownerId).listen((err) {
        debugPrint('[LivePlayer] 播放器底层错误: $err');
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
          isPlaying: true,
          error: null,
        );
        _resetHideControlsTimer();
      }
    } catch (e) {
      if (_isDisposed) return;
      debugPrint('[LivePlayer] 初始化直播引擎异常: $e');
      state = state.copyWith(
        isLoading: false,
        error: '直播引擎初始化失败: $e',
      );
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
