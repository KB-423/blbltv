import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../constants/api_constants.dart';

/// TV 播放器底层引擎调优与硬件硬解适配助手
/// 专为 Android TV 大屏（如联发科 Pentonic MT9655 / MT5877、晶晨 Amlogic、海思等 SOC）调优：
/// 1. 强制启用 MediaCodec 直通硬件解码并解除格式白名单 (`hwdec=mediacodec`, `hwdec-codecs=all`)
/// 2. 启用 GPU 渲染管线与工业级色调映射 (`vo=gpu`, `tone-mapping=bt.2446a`, `target-prim=bt.709`)，根除 HDR 发白褪色问题
/// 3. 等待 Native Surface 完全挂载后再解码，杜绝 Surface 缺失降级为软解 Buffer 拷贝模式
/// 4. 优化 Mali GPU 极速渲染着色器 (`profile=fast`, 禁用 deband/dither/高阶缩放)，解决 4K/高帧率丢帧与卡顿
/// 5. 纯 C 原生 OpenSL ES 音频驱动 (`ao=opensles`)，杜绝 Java AudioTrack CheckJNI 崩溃
class TvPlayerEngineHelper {
  TvPlayerEngineHelper._();

  /// 创建配置优化的高缓存 Player 实例
  static Player createPlayer({
    int bufferSize = 32 * 1024 * 1024,
  }) {
    return Player(
      configuration: PlayerConfiguration(
        bufferSize: bufferSize,
        // 在 Linux/Windows 等桌面端避免 mpv 启动独立窗口，统一通过 Flutter 纹理嵌入
        vo: Platform.isAndroid ? null : 'libmpv',
      ),
    );
  }

  /// 创建配置了 MediaCodec 硬解与色彩映射渲染管线的 VideoController
  static VideoController createVideoController(Player player) {
    return VideoController(
      player,
      configuration: VideoControllerConfiguration(
        enableHardwareAcceleration: true,
        hwdec: Platform.isAndroid ? 'mediacodec' : 'auto',
        // Android TV 大屏端使用 gpu (OpenGL ES) 渲染管线，使 libmpv (libplacebo) 的 GPU 着色器生效，
        // 从而支持全套工业级 HDR -> SDR 色调映射 (Tone-Mapping)，彻底根除 mediacodec_embed 绕过着色器直通 SDR Surface 导致的画面发白褪色；
        // Linux/Windows 等桌面开发与测试环境使用 libmpv，防止 mpv (vo=gpu) 弹出独立宿主窗口
        vo: Platform.isAndroid ? 'gpu' : 'libmpv',
      ),
    );
  }

  /// 针对大屏 SOC 与底层 libmpv 执行全套参数调优
  static Future<void> configurePlatformProperties(
    dynamic platform, {
    bool hasVideo = true,
    String? audioUrl,
    bool embeddedAudio = false,
    bool isLive = false,
    bool useHdrPassthrough = false,
  }) async {
    if (platform == null) return;

    // 0. 起始锁定暂停状态，严禁底层在未完成音画混合时偷跑音频
    if (!isLive) {
      await platform.setProperty('pause', 'yes');
    }

    if (Platform.isAndroid) {
      // 1. 音量上限与纯 C 原生 OpenSL ES 音频驱动调优
      // 关键：针对小米/定制 Android TV 深度调优，彻底根除 obtainBuffer err -11 死循环与高频日志卡顿:
      // - ao: 严格固定为 opensles (纯 C 原生 OpenSL ES 驱动)，杜绝 Java AudioTrack 触发小米专有 tv.audio SELinux 权限拒绝与 persist.xiaomi.dynamic.log 刷屏
      // - audio-buffer: 增大底层缓冲至 1.0 秒 (默认 0.2 秒极易因网络抖动下溢导致 AudioTrack 饿死)
      // - audio-stream-silence: 当网络下溢饥饿时自动输出静音帧，阻止 Xiaomi AudioTrack obtainBuffer 陷入连续循环刷屏
      // - audio-wait-open: 给底层音频驱动充足初始化与唤醒窗口 (0.3s)
      // - audio-resample-async: 动态重采样以维持音画时钟平滑同步，避免丢 sample
      // - audio-pitch-correction: 关闭以节省 TV CPU 计算开销
      await platform.setProperty('volume-max', '100');
      await platform.setProperty('ao', 'opensles');
      await platform.setProperty('audio-buffer', '1.0');
      await platform.setProperty('audio-stream-silence', 'yes');
      await platform.setProperty('audio-wait-open', '0.3');
      await platform.setProperty('audio-resample-async', '1');
      await platform.setProperty('audio-pitch-correction', 'no');

      // 2. 强制启用 Android MediaCodec 直通硬件解码，并开放全部视频编码格式支持 (HEVC/AV1/AVC)
      await platform.setProperty('hwdec', 'mediacodec');
      await platform.setProperty('hwdec-codecs', 'all');
      await platform.setProperty('opengl-es', 'yes');

      // 3. TV SOC (Mali GPU) 4K 极速渲染着色器配置 (彻底解决 4K/高码率丢帧与卡顿核心)
      // 启用 profile=fast 并禁用耗费算力的抖动与高阶滤波算法，避免每秒 5 亿像素渲染拖垮电视 GPU
      await platform.setProperty('profile', 'fast');
      await platform.setProperty('scale', 'bilinear');
      await platform.setProperty('cscale', 'bilinear');
      await platform.setProperty('dscale', 'bilinear');
      await platform.setProperty('dither', 'no');
      await platform.setProperty('dither-depth', 'no');
      await platform.setProperty('deband', 'no');
      await platform.setProperty('correct-downscaling', 'no');
      await platform.setProperty('linear-downscaling', 'no');
      await platform.setProperty('sigmoid-upscaling', 'no');
      // 开启自动动态场景峰值计算，保证 HDR 色调映射时画面明暗过渡自适应且不过曝
      await platform.setProperty('hdr-compute-peak', 'auto');
    } else {
      await platform.setProperty('hwdec', 'auto');
    }

    // 4. 网络高清流预读与大屏解复用器性能调优 (精简内存占用，防止 Android TV 触发内存回收与页置换卡顿)
    final int demuxerMax = isLive ? 24 * 1024 * 1024 : 48 * 1024 * 1024;
    final int demuxerBack = isLive ? 8 * 1024 * 1024 : 16 * 1024 * 1024;
    await platform.setProperty('demuxer-readahead-secs', isLive ? '10' : '20');
    await platform.setProperty('demuxer-max-bytes', '$demuxerMax');
    await platform.setProperty('demuxer-max-back-bytes', '$demuxerBack');
    await platform.setProperty('cache-secs', isLive ? '10' : '20');
    await platform.setProperty('network-timeout', '10');
    if (!isLive) {
      await platform.setProperty('force-seekable', 'yes');
    }

    // 5. 音视频严格时钟同步配置与平滑丢帧
    await platform.setProperty('video-sync', 'audio');
    await platform.setProperty('framedrop', 'vo');
    await platform.setProperty('video-sync-max-video-change', '5');
    await platform.setProperty('hr-seek', 'yes');
    await platform.setProperty('hr-seek-framedrop', 'yes');
    await platform.setProperty('autosync', '30');

    // 6. 全平台 HDR/BT.2020 到 SDR/BT.709 工业级色调映射 (Tone-Mapping)
    // 仅在 SDR 纹理输出模式下启用色调映射；当启用原生 SurfaceView HDR 直通时，保留原始色彩与峰值元数据交由电视面板硬件处理
    if (!useHdrPassthrough) {
      await platform.setProperty('target-colorspace-hint', 'no');
      await platform.setProperty('target-prim', 'bt.709');
      await platform.setProperty('target-trc', 'bt.1886');
      await platform.setProperty('tone-mapping', 'bt.2446a');
      await platform.setProperty('gamut-mapping', 'auto');
    }

    // 7. 全局 HTTP 请求头注入 (确保 MPV 下载外部 DASH audio-files 时带上合规 Referer 与 User-Agent)
    const headerString =
        'Referer: ${ApiConstants.defaultReferer},User-Agent: ${ApiConstants.defaultUserAgent}';
    await platform.setProperty('http-header-fields', headerString);

    // 8. 原子化音视频轨道配置 (未传即没有：先彻底清理旧轨道，再按入参显式启用或关闭 vid/aid)
    await platform.setProperty('vid', hasVideo ? 'auto' : 'no');
    await platform.setProperty('audio-files', '');
    if (audioUrl != null && audioUrl.isNotEmpty) {
      final safeAudioUrl = Platform.isWindows
          ? audioUrl.replaceAll(';', '\\;')
          : audioUrl.replaceAll(':', '\\:');
      await platform.setProperty('audio-files', safeAudioUrl);
      await platform.setProperty('aid', 'auto');
    } else if (embeddedAudio) {
      await platform.setProperty('aid', 'auto');
    } else {
      await platform.setProperty('aid', 'no');
    }
  }

  static const MethodChannel _mediaKitVideoChannel =
      MethodChannel('com.alexmercerind/media_kit_video');

  static Future<void> _cancelVideoParamsSubscription(dynamic pc) async {
    try {
      await pc?.videoParamsSubscription?.cancel();
    } catch (_) {}
  }

  /// 在任何媒体 open 之前预先触发 Android Native Surface 创建与精确尺寸匹配，
  /// 避免开流/首帧解码后因 Surface 尺寸变化重建 wid 并触发 widListener seek(0) 导致重头播放与音画脱节
  static Future<void> prewarmAndroidSurface(
    Player player,
    VideoController videoController, {
    int width = 1920,
    int height = 1080,
  }) async {
    if (!Platform.isAndroid) return;
    final int targetW = width > 0 ? width : 1920;
    final int targetH = height > 0 ? height : 1080;
    try {
      final dynamic pc = await videoController.platform.future;
      final dynamic widNotifier = pc?.wid;
      final dynamic rectNotifier = pc?.rect;
      await _cancelVideoParamsSubscription(pc);

      final Rect? curRect =
          rectNotifier is ValueNotifier<Rect?> ? rectNotifier.value : null;
      final int? curWid =
          widNotifier is ValueNotifier<int?> ? widNotifier.value : null;

      // 若 Surface 已存在且宽高已匹配目标流尺寸，直接复用既有 wid，避免无谓重建 Surface
      if (curWid != null &&
          curWid != 0 &&
          curRect != null &&
          curRect.width.round() == targetW &&
          curRect.height.round() == targetH) {
        return;
      }

      final handle = await player.handle;
      await _mediaKitVideoChannel.invokeMethod(
        'VideoOutputManager.SetSurfaceSize',
        {
          'handle': handle.toString(),
          'width': '$targetW',
          'height': '$targetH',
        },
      );

      if (rectNotifier is ValueNotifier<Rect?> &&
          widNotifier is ValueNotifier<int?>) {
        final completer = Completer<void>();
        void checkReady() {
          final w = widNotifier.value;
          final r = rectNotifier.value;
          if (w != null &&
              w != 0 &&
              r != null &&
              r.width.round() == targetW &&
              r.height.round() == targetH &&
              !completer.isCompleted) {
            completer.complete();
          }
        }

        checkReady();
        if (!completer.isCompleted) {
          widNotifier.addListener(checkReady);
          rectNotifier.addListener(checkReady);
          await completer.future.timeout(
            const Duration(milliseconds: 1200),
            onTimeout: () {},
          );
          widNotifier.removeListener(checkReady);
          rectNotifier.removeListener(checkReady);
        }
      }
    } catch (e) {
      debugPrint('[TvPlayerEngineHelper] 预热 Android Surface 异常: $e');
    }
  }

  /// 等待 Android Native Surface 完全绑定至 VideoController，并等待 widListener 锁内参数装配完成
  /// 杜绝在 Surface 缺失或 widListener 尚未完成时提前 open/play，引发画面重头 seek(0) 及音画脱节
  static Future<void> waitForSurfaceReady(
    VideoController videoController, {
    Duration timeout = const Duration(milliseconds: 3000),
  }) async {
    if (!Platform.isAndroid) {
      try {
        await videoController.platform.future.timeout(
          const Duration(milliseconds: 500),
          onTimeout: () => videoController.platform.future,
        );
      } catch (_) {}
      return;
    }

    try {
      final dynamic platformController = await videoController.platform.future;
      final dynamic widNotifier = platformController?.wid;
      if (widNotifier is ValueNotifier<int?> && widNotifier.value == null) {
        final widCompleter = Completer<void>();
        void onWidChanged() {
          if (widNotifier.value != null && !widCompleter.isCompleted) {
            widCompleter.complete();
          }
        }

        widNotifier.addListener(onWidChanged);
        await widCompleter.future.timeout(
          timeout,
          onTimeout: () {},
        );
        widNotifier.removeListener(onWidChanged);
      }

      try {
        await platformController?.lock?.synchronized(() async {});
      } catch (_) {}
    } catch (e) {
      debugPrint('[TvPlayerEngineHelper] 等待 Native Surface 异常: $e');
    }
  }

  /// 安全销毁 Player 句柄，第 0 毫秒强制静音、停流并等待 C 句柄释放完成
  static Future<void> safeDisposePlayer(Player? player) async {
    if (player == null) return;
    try {
      await player.setVolume(0);
      await player.stop();
    } catch (e) {
      debugPrint('[TvPlayerEngineHelper] 停止播放器异常: $e');
    }
    try {
      await player.dispose();
    } catch (e) {
      debugPrint('[TvPlayerEngineHelper] 释放底层 Player 异常: $e');
    }
  }
}
