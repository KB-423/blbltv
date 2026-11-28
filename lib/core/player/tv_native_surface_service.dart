import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

/// Android 原生 HDR SurfaceView 控制服务。
///
/// 仅在启用硬件 HDR 输出时通过 MethodChannel 唤醒原生底层 SurfaceView，
/// 获取其 `android.view.Surface` 的 JNI 全局指针 (--wid) 供 libmpv 直通绑定。
class TvNativeSurfaceService {
  TvNativeSurfaceService._() {
    if (Platform.isAndroid) {
      _channel.setMethodCallHandler(_handleMethodCall);
    }
  }

  static final TvNativeSurfaceService instance = TvNativeSurfaceService._();

  static const MethodChannel _channel =
      MethodChannel('cloud.kitasaitamablues.bili_tv/video_surface');

  /// 当前原生 SurfaceView 的 JNI 全局引用指针 (--wid)
  final ValueNotifier<int?> wid = ValueNotifier<int?>(null);

  int _surfaceWidth = 0;
  int _surfaceHeight = 0;
  bool _isVisible = false;

  int get surfaceWidth => _surfaceWidth;
  int get surfaceHeight => _surfaceHeight;
  bool get isVisible => _isVisible;

  Future<dynamic> _handleMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'onSurfaceAvailable':
        final args = call.arguments as Map?;
        final newWid = (args?['wid'] as num?)?.toInt();
        _surfaceWidth = (args?['width'] as num?)?.toInt() ?? 0;
        _surfaceHeight = (args?['height'] as num?)?.toInt() ?? 0;
        wid.value = (newWid != null && newWid != 0) ? newWid : null;
        break;
      case 'onSurfaceDestroyed':
        wid.value = null;
        _surfaceWidth = 0;
        _surfaceHeight = 0;
        break;
    }
  }

  /// 控制原生 SurfaceView 显示或隐藏（SDR 模式下保持隐藏）
  Future<void> setVisible(bool visible) async {
    if (!Platform.isAndroid) return;
    if (_isVisible == visible) return;
    _isVisible = visible;
    try {
      await _channel.invokeMethod('setVisible', {'visible': visible});
    } catch (e) {
      debugPrint('[TvNativeSurfaceService] setVisible error: $e');
    }
  }

  /// 同步视频真实分辨率与适配模式 (`contain` / `cover`)
  Future<void> setVideoSize(
    int width,
    int height, {
    BoxFit fit = BoxFit.contain,
  }) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('setVideoSize', {
        'width': width,
        'height': height,
        'fitMode': fit == BoxFit.cover ? 'cover' : 'contain',
      });
    } catch (e) {
      debugPrint('[TvNativeSurfaceService] setVideoSize error: $e');
    }
  }

  /// 主动查询并等待原生 SurfaceView 创建完成并返回有效的 wid
  Future<int?> waitForSurfaceReady({
    Duration timeout = const Duration(milliseconds: 1200),
  }) async {
    if (!Platform.isAndroid) return null;
    if (wid.value != null && wid.value != 0) return wid.value;

    try {
      final info = await _channel.invokeMapMethod<String, dynamic>('getSurfaceInfo');
      final existingWid = (info?['wid'] as num?)?.toInt();
      if (existingWid != null && existingWid != 0) {
        _surfaceWidth = (info?['width'] as num?)?.toInt() ?? 0;
        _surfaceHeight = (info?['height'] as num?)?.toInt() ?? 0;
        wid.value = existingWid;
        return existingWid;
      }
    } catch (_) {}

    final completer = Completer<int?>();
    void listener() {
      final current = wid.value;
      if (current != null && current != 0 && !completer.isCompleted) {
        completer.complete(current);
      }
    }

    wid.addListener(listener);
    final result = await completer.future.timeout(
      timeout,
      onTimeout: () => wid.value,
    );
    wid.removeListener(listener);
    return result;
  }
}
