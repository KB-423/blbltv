import 'package:flutter/material.dart';

/// 黑底 HDR 切换过渡遮罩组件。
///
/// 在 SDR 纹理渲染与原生 HDR SurfaceView 直通模式切换期间展示：
/// - 纯黑底色背景
/// - 居中「HDR 切换中」字体（支持自定义标签如「杜比视界 切换中」）
/// - 斜向高亮激光扫描线动效，扫描线扫过的文字区域即时由素灰变为高饱和 HDR 炫彩渐变
class TvHdrSwitchingOverlay extends StatefulWidget {
  final bool visible;
  final String label;

  const TvHdrSwitchingOverlay({
    super.key,
    required this.visible,
    this.label = 'HDR 切换中',
  });

  @override
  State<TvHdrSwitchingOverlay> createState() => _TvHdrSwitchingOverlayState();
}

class _TvHdrSwitchingOverlayState extends State<TvHdrSwitchingOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    );
    if (widget.visible) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(TvHdrSwitchingOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible && !oldWidget.visible) {
      _controller.repeat();
    } else if (!widget.visible && oldWidget.visible) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !widget.visible,
      child: AnimatedOpacity(
        opacity: widget.visible ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        child: ColoredBox(
          color: Colors.black,
          child: Center(
            child: widget.visible
                ? _buildScanlineContent()
                : const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }

  Widget _buildScanlineContent() {
    const textStyle = TextStyle(
      fontSize: 34,
      fontWeight: FontWeight.w800,
      letterSpacing: 3.0,
      height: 1.2,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            // 将动画进度映射至 [-0.15, 1.15]，确保扫描线完整从左上扫出右下
            final double sweep = _controller.value * 1.3 - 0.15;
            final double edgeEnd = sweep.clamp(0.0, 1.0);
            final double edgeStart = (sweep - 0.06).clamp(0.0, edgeEnd);
            final double colorStop1 = (edgeStart * 0.33).clamp(0.0, edgeStart);
            final double colorStop2 = (edgeStart * 0.66).clamp(colorStop1, edgeStart);

            return Stack(
              alignment: Alignment.center,
              children: [
                // 1. 底层素灰文字（未扫过部分）
                Text(
                  widget.label,
                  style: textStyle.copyWith(
                    color: Colors.white.withValues(alpha: 0.28),
                  ),
                ),

                // 2. 前景扫过变彩文字（斜向渐变遮罩）
                ShaderMask(
                  blendMode: BlendMode.srcIn,
                  shaderCallback: (bounds) {
                    return LinearGradient(
                      begin: const Alignment(-1.0, -0.45),
                      end: const Alignment(1.0, 0.45),
                      colors: const [
                        Color(0xFF00E5FF), // 极光青
                        Color(0xFFFF6699), // 哔哩粉
                        Color(0xFFFFD54F), // HDR 琥珀金
                        Color(0xFFB388FF), // 霓虹紫
                        Colors.white, // 扫描线强光锋面
                        Colors.transparent, // 未扫过保持透明露出素灰底字
                      ],
                      stops: [
                        0.0,
                        colorStop1,
                        colorStop2,
                        edgeStart,
                        edgeEnd,
                        (edgeEnd + 0.025).clamp(edgeEnd, 1.0),
                      ],
                    ).createShader(bounds);
                  },
                  child: Text(
                    widget.label,
                    style: textStyle.copyWith(color: Colors.white),
                  ),
                ),

                // 3. 同步斜向激光扫描线
                Positioned.fill(
                  child: CustomPaint(
                    painter: _DiagonalScanlinePainter(sweepProgress: sweep),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        Text(
          '正在切换高动态范围显示',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.48),
            fontSize: 13,
            letterSpacing: 1.5,
          ),
        ),
      ],
    );
  }
}

class _DiagonalScanlinePainter extends CustomPainter {
  final double sweepProgress;

  const _DiagonalScanlinePainter({required this.sweepProgress});

  @override
  void paint(Canvas canvas, Size size) {
    if (sweepProgress < -0.1 || sweepProgress > 1.1) return;

    final double centerX = size.width * sweepProgress;
    // 斜向倾角偏移量，与 LinearGradient(-1, -0.45)->(1, 0.45) 方向垂直匹配
    const double tiltDx = 14.0;
    const double overhangY = 6.0;

    final p1 = Offset(centerX + tiltDx, -overhangY);
    final p2 = Offset(centerX - tiltDx, size.height + overhangY);

    // 外层柔光光晕
    final glowPaint = Paint()
      ..color = const Color(0xFF00E5FF).withValues(alpha: 0.75)
      ..strokeWidth = 5.0
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5);
    canvas.drawLine(p1, p2, glowPaint);

    // 内核锐利白光扫描线
    final corePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.95)
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(p1, p2, corePaint);
  }

  @override
  bool shouldRepaint(_DiagonalScanlinePainter oldDelegate) {
    return oldDelegate.sweepProgress != sweepProgress;
  }
}
