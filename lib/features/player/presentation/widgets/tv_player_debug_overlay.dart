import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/player/global_player_manager.dart';
import '../../../../core/theme/tv_theme.dart';

/// 播放器极客/调试统计信息面板 (Stats for Nerds)
/// 通过 GlobalPlayerManager 标准化遥测快照采集数据，完全不依赖底层 MediaKit 类型
class TvPlayerDebugOverlay extends ConsumerStatefulWidget {
  final String title;
  final int qn;
  final String cdnUrl;

  const TvPlayerDebugOverlay({
    super.key,
    required this.title,
    required this.qn,
    required this.cdnUrl,
  });

  @override
  ConsumerState<TvPlayerDebugOverlay> createState() =>
      _TvPlayerDebugOverlayState();
}

class _TvPlayerDebugOverlayState extends ConsumerState<TvPlayerDebugOverlay> {
  Timer? _refreshTimer;

  // 调试信息字段
  String _hwdec = '检测中...';
  bool _isHardware = false;
  String _videoCodec = '检测中...';
  String _audioCodec = '检测中...';
  String _resolution = '0x0';

  // 真实渲染帧率与丢帧统计
  double _renderedFps = 0.0;
  double _nominalFps = 60.0;
  int _droppedFrames = 0;
  int _dropRatePerSec = 0;
  int _lastDropped = 0;
  DateTime? _lastSampleTime;

  String _sourceColorSpace = 'SDR (Rec.709 8-bit)';
  String _colorRenderMode = 'SDR 原生直通';
  String _bitrate = '0 kbps';
  String _cdnHost = '';

  @override
  void initState() {
    super.initState();
    _extractCdnHost();
    _updateMetrics();
    // 每 1 秒轻量拉取一次实时渲染帧率与解码状态
    _refreshTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        _updateMetrics();
      }
    });
  }

  @override
  void didUpdateWidget(covariant TvPlayerDebugOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cdnUrl != widget.cdnUrl) {
      _extractCdnHost();
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  void _extractCdnHost() {
    if (widget.cdnUrl.isEmpty) {
      _cdnHost = '未获取';
      return;
    }
    try {
      final uri = Uri.parse(widget.cdnUrl);
      _cdnHost =
          '${uri.host}${uri.hasPort && uri.port != 443 && uri.port != 80 ? ':${uri.port}' : ''}';
    } catch (_) {
      _cdnHost = widget.cdnUrl;
    }
  }

  Future<void> _updateMetrics() async {
    final telemetry = await ref
        .read(globalPlayerManagerProvider.notifier)
        .getTelemetrySnapshot(widget.qn);
    if (telemetry == null || !mounted) return;

    final now = DateTime.now();
    final double elapsedSec = _lastSampleTime != null
        ? now.difference(_lastSampleTime!).inMilliseconds / 1000.0
        : 1.0;
    _lastSampleTime = now;

    final int dropped = telemetry.droppedFrames;
    final int dropDelta = (dropped >= _lastDropped && _lastDropped > 0)
        ? (dropped - _lastDropped)
        : 0;
    _lastDropped = dropped;
    final int dropRate =
        elapsedSec > 0 ? (dropDelta / elapsedSec).round() : dropDelta;

    final String resStr = telemetry.width > 0 && telemetry.height > 0
        ? '${telemetry.width} x ${telemetry.height}'
        : '缓冲就绪中';

    setState(() {
      _hwdec = telemetry.hwdecLabel;
      _isHardware = telemetry.isHardwareDecode;
      _videoCodec = telemetry.videoCodec;
      _audioCodec = telemetry.audioCodec;
      _renderedFps = telemetry.actualRenderedFps;
      _nominalFps = telemetry.sourceFps;
      _resolution = resStr;
      _sourceColorSpace = telemetry.sourceColorSpace;
      _colorRenderMode = telemetry.colorRenderMode;
      _droppedFrames = dropped;
      _dropRatePerSec = dropRate;
      _bitrate = telemetry.bitrate;
    });
  }

  @override
  Widget build(BuildContext context) {
    // 渲染帧率颜色判定
    Color fpsColor = Colors.greenAccent;
    if (_nominalFps > 0) {
      final double ratio = _renderedFps / _nominalFps;
      if (ratio < 0.6) {
        fpsColor = Colors.redAccent;
      } else if (ratio < 0.9) {
        fpsColor = Colors.amberAccent;
      }
    }

    final bool isHdr = _sourceColorSpace.contains('HDR');

    return Container(
      constraints: const BoxConstraints(maxWidth: 380),
      margin: const EdgeInsets.all(24),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: TvTheme.biliPink.withValues(alpha: 0.6),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 顶部标题与状态指示灯
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.terminal_rounded,
                    size: 16,
                    color: TvTheme.biliPink,
                  ),
                  SizedBox(width: 8),
                  Text(
                    '播放器极客信息 (Debug)',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _isHardware ? Colors.greenAccent : Colors.orangeAccent,
                  boxShadow: [
                    BoxShadow(
                      color: (_isHardware
                              ? Colors.greenAccent
                              : Colors.orangeAccent)
                          .withValues(alpha: 0.6),
                      blurRadius: 6,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1, color: Colors.white24),
          const SizedBox(height: 10),

          // 指标列表
          _buildItem(
            '解码加速',
            _hwdec,
            color: _isHardware ? Colors.greenAccent : Colors.amberAccent,
            isBold: true,
          ),
          _buildItem('视频编码', _videoCodec.toUpperCase()),
          _buildItem(
            '实时帧率',
            '${_renderedFps.toStringAsFixed(1)} FPS  (源: ${_nominalFps.toStringAsFixed(1)})',
            color: fpsColor,
            isBold: true,
          ),
          _buildItem('画面尺寸', _resolution),
          _buildItem(
            '片源色域',
            _sourceColorSpace,
            color: isHdr ? Colors.cyanAccent : Colors.white70,
            isBold: isHdr,
          ),
          _buildItem(
            '色彩渲染',
            _colorRenderMode,
            color: isHdr ? Colors.amberAccent : Colors.white60,
            isBold: isHdr,
          ),
          _buildItem(
            '音频解码',
            _audioCodec,
            color: Colors.lightGreenAccent,
          ),
          _buildItem('瞬时码率', _bitrate),
          _buildItem(
            '丢帧统计',
            '$_droppedFrames 帧${_dropRatePerSec > 0 ? ' (+$_dropRatePerSec 帧/秒)' : ''}',
            color: _dropRatePerSec > 0 ? Colors.redAccent : Colors.white70,
            isBold: _dropRatePerSec > 0,
          ),
          _buildItem('CDN 节点', _cdnHost, isSmall: true),
        ],
      ),
    );
  }

  Widget _buildItem(
    String label,
    String value, {
    Color? color,
    bool isBold = false,
    bool isSmall = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(
              '$label:',
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 11.5,
                fontFamily: 'monospace',
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color ?? Colors.white,
                fontSize: isSmall ? 10.5 : 12,
                fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
                fontFamily: 'monospace',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
