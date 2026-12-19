import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'danmaku_model.dart';
import 'danmaku_repository.dart';
import 'danmaku_settings_provider.dart';

/// 高性能 10-foot TV 弹幕渲染层（VSync 驱动 Single CustomPaint，零每帧 Widget 重建）
///
/// 特性：
/// - 自动按 6 分钟分片拉取并预取 B 站真实弹幕（Protobuf seg.so + XML 兜底）
/// - 滚动/顶部/底部三类轨道防重叠分配，支持播放/暂停/倍速/Seek 同步
/// - 描边+填充双层缓存 TextPainter，强对比度适配亮暗 HDR/SDR 视频画面
/// - 全程 IgnorePointer + ExcludeSemantics，绝不拦截遥控器焦点
class TvDanmakuOverlay extends ConsumerStatefulWidget {
  final int cid;
  final Duration position;
  final bool isPlaying;
  final double playbackSpeed;

  /// 可选局部覆写；为空时自动读取全局 [danmakuSettingsProvider]
  final bool? enabled;
  final double? fontSizeScale;
  final double? speedScale;
  final double? displayArea;
  final double? opacity;

  const TvDanmakuOverlay({
    super.key,
    required this.cid,
    required this.position,
    required this.isPlaying,
    this.playbackSpeed = 1.0,
    this.enabled,
    this.fontSizeScale,
    this.speedScale,
    this.displayArea,
    this.opacity,
  });

  @override
  ConsumerState<TvDanmakuOverlay> createState() => _TvDanmakuOverlayState();
}

class _TvDanmakuOverlayState extends ConsumerState<TvDanmakuOverlay>
    with SingleTickerProviderStateMixin {
  static const int _maxActiveItems = 56;
  static const double _baseScrollDurationSec = 7.8;
  static const double _fixedDurationSec = 4.0;
  static const double _horizontalGapPx = 28.0;
  static const double _topSafeInsetPx = 18.0;

  late final Ticker _ticker;
  final ValueNotifier<int> _paintTick = ValueNotifier<int>(0);
  late final _DanmakuCanvasPainter _painter = _DanmakuCanvasPainter(
    active: _active,
    repaint: _paintTick,
  );
  final Map<int, Timer> _segmentRetryTimers = <int, Timer>{};

  Duration _lastTickerElapsed = Duration.zero;
  double _clockMs = 0.0;
  int _lastSyncedPositionMs = 0;

  int _loadedCid = 0;
  int _loadEpoch = 0;
  final Set<int> _requestedSegments = <int>{};
  final Set<int> _seenIds = <int>{};
  final List<DanmakuItem> _timeline = <DanmakuItem>[];
  int _cursor = 0;

  final List<_ActiveDanmaku> _active = <_ActiveDanmaku>[];
  Size _viewportSize = Size.zero;

  bool _effectiveEnabled = true;
  double _effectiveFontSizeScale = 1.0;
  double _effectiveSpeedScale = 1.0;
  double _effectiveDisplayArea = 0.75;
  double _effectiveOpacity = 0.88;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _clockMs = widget.position.inMilliseconds.toDouble();
    _lastSyncedPositionMs = widget.position.inMilliseconds;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncCidAndSegments();
      _syncTickerState();
    });
  }

  @override
  void didUpdateWidget(TvDanmakuOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.cid != oldWidget.cid) {
      _resetForNewCid();
      _syncCidAndSegments();
    } else {
      final nextPosMs = widget.position.inMilliseconds;
      if (nextPosMs != _lastSyncedPositionMs) {
        final delta = nextPosMs - _clockMs;
        if (delta.abs() > 1600 || delta < -500) {
          // 发生 Seek、回退重播或剧集切换：清空当前屏幕弹幕并二分定位到新时间点
          _clearActive();
          _clockMs = nextPosMs.toDouble();
          _cursor = _lowerBound(_timeline, nextPosMs);
        } else {
          // 轻量同步，消除长时间播放漂移
          _clockMs = nextPosMs.toDouble();
        }
        _lastSyncedPositionMs = nextPosMs;
        _ensureSegmentsForPosition(nextPosMs);
      }
    }

    _syncTickerState();
  }

  @override
  void dispose() {
    for (final timer in _segmentRetryTimers.values) {
      timer.cancel();
    }
    _segmentRetryTimers.clear();
    _ticker.dispose();
    _clearActive();
    _paintTick.dispose();
    super.dispose();
  }

  void _resetForNewCid() {
    _loadEpoch++;
    _loadedCid = widget.cid;
    for (final timer in _segmentRetryTimers.values) {
      timer.cancel();
    }
    _segmentRetryTimers.clear();
    _requestedSegments.clear();
    _seenIds.clear();
    _timeline.clear();
    _cursor = 0;
    _clearActive();
    _clockMs = widget.position.inMilliseconds.toDouble();
    _lastSyncedPositionMs = widget.position.inMilliseconds;
    _paintTick.value++;
  }

  void _syncCidAndSegments() {
    if (!_effectiveEnabled || widget.cid <= 0) return;
    if (_loadedCid != widget.cid) {
      _resetForNewCid();
    }
    _ensureSegmentsForPosition(widget.position.inMilliseconds);
  }

  void _ensureSegmentsForPosition(int positionMs) {
    if (!_effectiveEnabled || widget.cid <= 0) return;
    final currentSeg = DanmakuRepository.segmentIndexForMs(positionMs);
    _requestSegment(widget.cid, currentSeg);

    // 距离下一个 6 分钟分片不足 20 秒时提前预取
    final segEndMs = currentSeg * DanmakuRepository.segmentDurationMs;
    if (segEndMs - positionMs <= 20000) {
      _requestSegment(widget.cid, currentSeg + 1);
    }
  }

  Future<void> _requestSegment(int cid, int segmentIndex) async {
    if (cid <= 0 || segmentIndex <= 0) return;
    if (!_requestedSegments.add(segmentIndex)) return;
    final epoch = _loadEpoch;

    final repo = ref.read(danmakuRepositoryProvider);
    final result = await repo.fetchSegmentResult(
      cid: cid,
      segmentIndex: segmentIndex,
    );
    if (!mounted || epoch != _loadEpoch || cid != widget.cid) return;
    if (!result.succeeded) {
      // 网络失败时延迟释放分片锁，允许后续播放进度再次触发拉取，避免后续弹幕永久断流
      _segmentRetryTimers[segmentIndex]?.cancel();
      _segmentRetryTimers[segmentIndex] = Timer(const Duration(seconds: 5), () {
        _segmentRetryTimers.remove(segmentIndex);
        if (mounted && epoch == _loadEpoch && cid == widget.cid) {
          _requestedSegments.remove(segmentIndex);
        }
      });
      return;
    }
    final fetched = result.items;
    if (fetched.isEmpty) return;

    var added = false;
    for (final item in fetched) {
      if (_seenIds.add(item.id)) {
        _timeline.add(item);
        added = true;
      }
    }
    if (added) {
      _timeline.sort((a, b) => a.progressMs.compareTo(b.progressMs));
      _cursor = _lowerBound(_timeline, _clockMs.round());
      _syncTickerState();
    }
  }

  void _syncTickerState() {
    final shouldRun =
        _effectiveEnabled &&
        widget.isPlaying &&
        widget.cid > 0 &&
        (_timeline.isNotEmpty || _active.isNotEmpty);
    if (shouldRun) {
      if (!_ticker.isActive) {
        _lastTickerElapsed = Duration.zero;
        _ticker.start();
      }
    } else {
      if (_ticker.isActive) {
        _ticker.stop();
        _lastTickerElapsed = Duration.zero;
      }
      if (!_effectiveEnabled && _active.isNotEmpty) {
        _clearActive();
      }
    }
  }

  void _onTick(Duration elapsed) {
    if (!mounted || !_effectiveEnabled || !widget.isPlaying) return;
    final dtSec = _lastTickerElapsed == Duration.zero
        ? 0.016
        : ((elapsed - _lastTickerElapsed).inMicroseconds / 1000000.0).clamp(0.0, 0.08);
    _lastTickerElapsed = elapsed;

    final effectivePlaybackSpeed = widget.playbackSpeed.clamp(0.5, 3.0);
    _clockMs += dtSec * 1000.0 * effectivePlaybackSpeed;

    final width = _viewportSize.width;
    final height = _viewportSize.height;
    if (width <= 0 || height <= 0) return;

    // 1. 推进并回收已离开屏幕或超时的弹幕（防止极端情况下弹幕卡驻屏幕）
    final effectiveDt = dtSec * effectivePlaybackSpeed;
    var removedThisFrame = 0;
    for (var i = _active.length - 1; i >= 0; i--) {
      final item = _active[i];
      item.elapsedSec += effectiveDt;
      if (item.mode == DanmakuMode.scroll) {
        item.x -= item.speedPxPerSec * effectiveDt;
        if (!item.x.isFinite ||
            !item.speedPxPerSec.isFinite ||
            item.speedPxPerSec <= 0 ||
            item.x + item.width < -16.0 ||
            item.elapsedSec >= 14.0) {
          item.dispose();
          _active.removeAt(i);
          removedThisFrame++;
        }
      } else {
        if (!item.elapsedSec.isFinite || item.elapsedSec >= _fixedDurationSec) {
          item.dispose();
          _active.removeAt(i);
          removedThisFrame++;
        }
      }
    }

    // 2. 发射到达当前时间点的弹幕
    final nowMs = _clockMs.round();
    var spawnedThisFrame = 0;
    while (_cursor < _timeline.length && _timeline[_cursor].progressMs <= nowMs) {
      final dm = _timeline[_cursor++];
      // 丢弃超过 1.2 秒的历史积压，防止切回前台瞬间刷屏
      if (nowMs - dm.progressMs > 1200) continue;
      if (_active.length >= _maxActiveItems || spawnedThisFrame >= 6) {
        continue;
      }
      if (_trySpawn(dm, width, height)) {
        spawnedThisFrame++;
      }
    }

    if (_active.isNotEmpty || spawnedThisFrame > 0 || removedThisFrame > 0) {
      _paintTick.value++;
    }
  }

  bool _trySpawn(DanmakuItem dm, double width, double height) {
    final fontSize = (18.5 * _effectiveFontSizeScale).clamp(13.0, 30.0);
    final lineHeight = fontSize * 1.38;
    final usableHeight = ((height - _topSafeInsetPx * 2) * _effectiveDisplayArea).clamp(
      lineHeight,
      height,
    );
    final trackCount = math.max(1, (usableHeight / lineHeight).floor());

    final strokePainter = TextPainter(
      text: TextSpan(
        text: dm.content,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2
            ..strokeJoin = StrokeJoin.round
            ..color = Colors.black.withValues(alpha: _effectiveOpacity * 0.85),
        ),
      ),
      maxLines: 1,
      textDirection: TextDirection.ltr,
    )..layout();

    final fillPainter = TextPainter(
      text: TextSpan(
        text: dm.content,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
          color: Color(dm.color).withValues(alpha: _effectiveOpacity),
        ),
      ),
      maxLines: 1,
      textDirection: TextDirection.ltr,
    )..layout();

    final itemWidth = fillPainter.width;

    if (dm.mode == DanmakuMode.scroll) {
      final safeSpeedScale = _effectiveSpeedScale.clamp(0.5, 2.5);
      final durationSec = _baseScrollDurationSec / safeSpeedScale;
      final speedPxPerSec = math.max(40.0, (width + itemWidth) / durationSec);
      final track = _allocateScrollTrack(
        trackCount: trackCount,
        viewportWidth: width,
        newSpeed: speedPxPerSec,
      );
      if (track < 0) {
        strokePainter.dispose();
        fillPainter.dispose();
        return false;
      }
      _active.add(
        _ActiveDanmaku(
          mode: DanmakuMode.scroll,
          track: track,
          x: width + 8.0,
          y: _topSafeInsetPx + track * lineHeight,
          width: itemWidth,
          speedPxPerSec: speedPxPerSec,
          strokePainter: strokePainter,
          fillPainter: fillPainter,
        ),
      );
      return true;
    }

    // 顶部/底部居中固定弹幕
    final fixedTrackCount = math.max(1, math.min(trackCount, 6));
    final track = _allocateFixedTrack(dm.mode, fixedTrackCount);
    if (track < 0) {
      strokePainter.dispose();
      fillPainter.dispose();
      return false;
    }
    final y = dm.mode == DanmakuMode.top
        ? _topSafeInsetPx + track * lineHeight
        : height - _topSafeInsetPx - (track + 1) * lineHeight;
    _active.add(
      _ActiveDanmaku(
        mode: dm.mode,
        track: track,
        x: ((width - itemWidth) / 2.0).clamp(16.0, width),
        y: y.clamp(_topSafeInsetPx, math.max(_topSafeInsetPx, height - lineHeight)),
        width: itemWidth,
        speedPxPerSec: 0,
        strokePainter: strokePainter,
        fillPainter: fillPainter,
      ),
    );
    return true;
  }

  int _allocateScrollTrack({
    required int trackCount,
    required double viewportWidth,
    required double newSpeed,
  }) {
    for (var track = 0; track < trackCount; track++) {
      _ActiveDanmaku? rightmost;
      for (final item in _active) {
        if (item.mode == DanmakuMode.scroll && item.track == track) {
          if (rightmost == null || (item.x + item.width) > (rightmost.x + rightmost.width)) {
            rightmost = item;
          }
        }
      }
      if (rightmost == null) return track;

      final tailX = rightmost.x + rightmost.width;
      // 1. 入场防碰撞：前一条弹幕尾巴必须完全离开右侧入口并留出间距
      if (tailX + _horizontalGapPx > viewportWidth) continue;

      // 2. 追及防碰撞：若新弹幕更快，确保它在前一条离开屏幕前不会追上
      if (newSpeed > rightmost.speedPxPerSec) {
        final timeForPrevToExit = tailX / rightmost.speedPxPerSec;
        final newDistInThatTime = newSpeed * timeForPrevToExit;
        if (newDistInThatTime + _horizontalGapPx > viewportWidth) continue;
      }
      return track;
    }
    return -1;
  }

  int _allocateFixedTrack(DanmakuMode mode, int maxTracks) {
    for (var track = 0; track < maxTracks; track++) {
      final occupied = _active.any((item) => item.mode == mode && item.track == track);
      if (!occupied) return track;
    }
    return -1;
  }

  int _lowerBound(List<DanmakuItem> list, int targetMs) {
    var low = 0;
    var high = list.length;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (list[mid].progressMs < targetMs) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }

  void _clearActive() {
    for (final item in _active) {
      item.dispose();
    }
    _active.clear();
    _paintTick.value++;
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(danmakuSettingsProvider);
    final nextEnabled = widget.enabled ?? settings.enabled;
    final nextFontSize = widget.fontSizeScale ?? settings.fontSizeScale;
    final nextSpeed = widget.speedScale ?? settings.speedScale;
    final nextArea = widget.displayArea ?? settings.displayArea;
    final nextOpacity = widget.opacity ?? settings.opacity;

    final enabledChanged = nextEnabled != _effectiveEnabled;
    _effectiveEnabled = nextEnabled;
    _effectiveFontSizeScale = nextFontSize;
    _effectiveSpeedScale = nextSpeed;
    _effectiveDisplayArea = nextArea;
    _effectiveOpacity = nextOpacity;

    if (enabledChanged) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_effectiveEnabled) {
          _syncCidAndSegments();
        }
        _syncTickerState();
      });
    }

    if (!_effectiveEnabled || widget.cid <= 0) {
      return const SizedBox.shrink();
    }

    return IgnorePointer(
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, constraints) {
            _viewportSize = Size(constraints.maxWidth, constraints.maxHeight);
            return RepaintBoundary(
              child: CustomPaint(
                size: _viewportSize,
                painter: _painter,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ActiveDanmaku {
  final DanmakuMode mode;
  final int track;
  double x;
  final double y;
  final double width;
  final double speedPxPerSec;
  final TextPainter strokePainter;
  final TextPainter fillPainter;
  double elapsedSec = 0.0;

  _ActiveDanmaku({
    required this.mode,
    required this.track,
    required this.x,
    required this.y,
    required this.width,
    required this.speedPxPerSec,
    required this.strokePainter,
    required this.fillPainter,
  });

  void dispose() {
    strokePainter.dispose();
    fillPainter.dispose();
  }
}

class _DanmakuCanvasPainter extends CustomPainter {
  final List<_ActiveDanmaku> active;

  _DanmakuCanvasPainter({required this.active, required super.repaint});

  @override
  void paint(Canvas canvas, Size size) {
    if (active.isEmpty) return;
    for (final item in active) {
      final offset = Offset(item.x, item.y);
      item.strokePainter.paint(canvas, offset);
      item.fillPainter.paint(canvas, offset);
    }
  }

  @override
  bool shouldRepaint(covariant _DanmakuCanvasPainter oldDelegate) => false;
}
