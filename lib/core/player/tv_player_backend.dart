import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// 底层播放引擎向上汇报的标准化事件类型。
enum TvBackendEventType { state, firstFrame, completed, error }

/// 底层播放引擎的标准化状态/事件消息。
class TvBackendEvent {
  final TvBackendEventType type;
  final int epoch;
  final Duration position;
  final Duration duration;
  final Duration buffered;
  final bool isPlaying;
  final bool isBuffering;
  final bool firstFrameRendered;
  final int videoWidth;
  final int videoHeight;
  final String? errorMessage;

  const TvBackendEvent({
    required this.type,
    required this.epoch,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.buffered = Duration.zero,
    this.isPlaying = false,
    this.isBuffering = false,
    this.firstFrameRendered = false,
    this.videoWidth = 0,
    this.videoHeight = 0,
    this.errorMessage,
  });
}

/// 跨平台播放后端抽象接口。
///
/// Android 端由原生 Jetpack Media3 (ExoPlayer) + SurfaceView + MergingMediaSource 实现；
/// 测试环境可替换为可控桩实现，避免阻塞于原生 Channel。
abstract class TvPlayerBackend {
  Stream<TvBackendEvent> get events;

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
  });

  Future<void> play();

  Future<void> pause();

  Future<void> stop({bool hideSurface = true});

  Future<void> seekTo(Duration position);

  Future<void> setVolume(double volume);

  Future<void> setRate(double rate);

  Future<void> setSurfaceFit(BoxFit fit);

  Future<void> setSurfaceVisible(bool visible);

  Future<void> dispose();
}

/// Android 原生 Media3 (ExoPlayer) 通道实现。
class MethodChannelTvPlayerBackend implements TvPlayerBackend {
  static const MethodChannel _methodChannel = MethodChannel(
    'cloud.kitasaitamablues.bili_tv/media3_player',
  );
  static const EventChannel _eventChannel = EventChannel(
    'cloud.kitasaitamablues.bili_tv/media3_events',
  );

  final StreamController<TvBackendEvent> _eventController =
      StreamController<TvBackendEvent>.broadcast();
  StreamSubscription<dynamic>? _rawSub;

  MethodChannelTvPlayerBackend() {
    if (Platform.isAndroid) {
      _rawSub = _eventChannel.receiveBroadcastStream().listen(
        _onRawEvent,
        onError: (Object err) {
          debugPrint('[Media3Backend] EventChannel error: $err');
        },
      );
    }
  }

  @override
  Stream<TvBackendEvent> get events => _eventController.stream;

  void _onRawEvent(dynamic raw) {
    if (raw is! Map || _eventController.isClosed) return;
    final typeStr = raw['type'] as String? ?? 'state';
    final epoch = (raw['epoch'] as num?)?.toInt() ?? 0;

    switch (typeStr) {
      case 'firstFrame':
        _eventController.add(
          TvBackendEvent(
            type: TvBackendEventType.firstFrame,
            epoch: epoch,
            firstFrameRendered: true,
            videoWidth: (raw['videoWidth'] as num?)?.toInt() ?? 0,
            videoHeight: (raw['videoHeight'] as num?)?.toInt() ?? 0,
          ),
        );
        break;
      case 'completed':
        _eventController.add(
          TvBackendEvent(type: TvBackendEventType.completed, epoch: epoch),
        );
        break;
      case 'error':
        _eventController.add(
          TvBackendEvent(
            type: TvBackendEventType.error,
            epoch: epoch,
            errorMessage: raw['message'] as String? ?? 'Media3 error',
          ),
        );
        break;
      default:
        _eventController.add(
          TvBackendEvent(
            type: TvBackendEventType.state,
            epoch: epoch,
            position: Duration(
              milliseconds: (raw['positionMs'] as num?)?.toInt() ?? 0,
            ),
            duration: Duration(
              milliseconds: (raw['durationMs'] as num?)?.toInt() ?? 0,
            ),
            buffered: Duration(
              milliseconds: (raw['bufferedMs'] as num?)?.toInt() ?? 0,
            ),
            isPlaying: raw['isPlaying'] as bool? ?? false,
            isBuffering: raw['isBuffering'] as bool? ?? false,
            firstFrameRendered: raw['firstFrameRendered'] as bool? ?? false,
            videoWidth: (raw['videoWidth'] as num?)?.toInt() ?? 0,
            videoHeight: (raw['videoHeight'] as num?)?.toInt() ?? 0,
          ),
        );
        break;
    }
  }

  Future<void> _safeInvoke(String method, [Map<String, dynamic>? args]) async {
    if (!Platform.isAndroid) return;
    try {
      await _methodChannel.invokeMethod(method, args);
    } on MissingPluginException {
      // Widget test 或无原生宿主环境下静默忽略
    } catch (e) {
      debugPrint('[Media3Backend] $method error: $e');
    }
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
  }) {
    return _safeInvoke('mountMedia', {
      'epoch': epoch,
      'videoUrl': videoUrl,
      'audioUrl': audioUrl,
      'videoFallbackUrls': videoFallbackUrls,
      'audioFallbackUrls': audioFallbackUrls,
      'headers': headers,
      'startPositionMs': startPosition.inMilliseconds,
      'autoPlay': autoPlay,
      'isLive': isLive,
      'volume': volume,
      'rate': rate,
      'fitMode': fit == BoxFit.cover ? 'cover' : 'contain',
      'videoWidth': videoWidth,
      'videoHeight': videoHeight,
      'useHdr': useHdr,
    });
  }

  @override
  Future<void> play() => _safeInvoke('play');

  @override
  Future<void> pause() => _safeInvoke('pause');

  @override
  Future<void> stop({bool hideSurface = true}) =>
      _safeInvoke('stop', {'hideSurface': hideSurface});

  @override
  Future<void> seekTo(Duration position) =>
      _safeInvoke('seekTo', {'positionMs': position.inMilliseconds});

  @override
  Future<void> setVolume(double volume) =>
      _safeInvoke('setVolume', {'volume': volume});

  @override
  Future<void> setRate(double rate) => _safeInvoke('setRate', {'rate': rate});

  @override
  Future<void> setSurfaceFit(BoxFit fit) => _safeInvoke('setSurfaceFit', {
    'fitMode': fit == BoxFit.cover ? 'cover' : 'contain',
  });

  @override
  Future<void> setSurfaceVisible(bool visible) =>
      _safeInvoke('setSurfaceVisible', {'visible': visible});

  @override
  Future<void> dispose() async {
    await _rawSub?.cancel();
    _rawSub = null;
    await _eventController.close();
  }
}

/// 测试/桌面无原生宿主时的轻量空实现。
class NoopTvPlayerBackend implements TvPlayerBackend {
  final StreamController<TvBackendEvent> _controller =
      StreamController<TvBackendEvent>.broadcast();

  int _lastEpoch = 0;

  @override
  Stream<TvBackendEvent> get events => _controller.stream;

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
    _lastEpoch = epoch;
    if (!_controller.isClosed) {
      _controller.add(
        TvBackendEvent(
          type: TvBackendEventType.state,
          epoch: epoch,
          position: startPosition,
          isPlaying: autoPlay,
          isBuffering: false,
          firstFrameRendered: autoPlay,
          videoWidth: videoWidth,
          videoHeight: videoHeight,
        ),
      );
    }
  }

  @override
  Future<void> play() async {
    if (!_controller.isClosed) {
      _controller.add(
        TvBackendEvent(
          type: TvBackendEventType.state,
          epoch: _lastEpoch,
          isPlaying: true,
        ),
      );
    }
  }

  @override
  Future<void> pause() async {
    if (!_controller.isClosed) {
      _controller.add(
        TvBackendEvent(
          type: TvBackendEventType.state,
          epoch: _lastEpoch,
          isPlaying: false,
        ),
      );
    }
  }

  @override
  Future<void> stop({bool hideSurface = true}) async {
    if (!_controller.isClosed) {
      _controller.add(
        TvBackendEvent(
          type: TvBackendEventType.state,
          epoch: _lastEpoch,
          isPlaying: false,
          firstFrameRendered: false,
        ),
      );
    }
  }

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
    await _controller.close();
  }
}
