import 'package:flutter/material.dart';

/// 原生图标启动页之后的 Flutter 品牌启动页。
///
/// 2233 娘居中，底部显示独立 `bilibili` 字标。该页面不获取焦点，
/// 全局初始化完成后由上层切换到应用主页。
class TvSplashPage extends StatefulWidget {
  final bool reduceMotion;

  const TvSplashPage({super.key, this.reduceMotion = false});

  @override
  State<TvSplashPage> createState() => _TvSplashPageState();
}

class _TvSplashPageState extends State<TvSplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _characterOpacity;
  late final Animation<double> _characterScale;
  late final Animation<double> _wordmarkOpacity;
  late final Animation<Offset> _wordmarkOffset;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _characterOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.68, curve: Curves.easeOutCubic),
    );
    _characterScale = Tween<double>(begin: 0.94, end: 1).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.78, curve: Curves.easeOutCubic),
      ),
    );
    _wordmarkOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.22, 0.82, curve: Curves.easeOutCubic),
    );
    _wordmarkOffset =
        Tween<Offset>(begin: const Offset(0, 0.18), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _controller,
            curve: const Interval(0.22, 1.0, curve: Curves.easeOutCubic),
          ),
        );

    if (widget.reduceMotion) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeFocus(
      child: Semantics(
        container: true,
        label: '哔哩哔哩正在启动',
        child: ColoredBox(
          color: Colors.white,
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 900;
                final characterWidth = (constraints.maxWidth * 0.27)
                    .clamp(compact ? 300.0 : 360.0, 600.0)
                    .toDouble();
                final wordmarkWidth = (constraints.maxWidth * 0.075)
                    .clamp(compact ? 104.0 : 120.0, 160.0)
                    .toDouble();

                return Column(
                  children: [
                    Expanded(
                      child: Center(
                        child: FadeTransition(
                          opacity: _characterOpacity,
                          child: ScaleTransition(
                            scale: _characterScale,
                            child: Image.asset(
                              'assets/brand/bilibili_splash_2233.png',
                              width: characterWidth,
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.high,
                              semanticLabel: '哔哩哔哩 22 娘和 33 娘',
                            ),
                          ),
                        ),
                      ),
                    ),
                    FadeTransition(
                      opacity: _wordmarkOpacity,
                      child: SlideTransition(
                        position: _wordmarkOffset,
                        child: Image.asset(
                          'assets/brand/bilibili_wordmark.png',
                          width: wordmarkWidth,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                          semanticLabel: 'bilibili',
                        ),
                      ),
                    ),
                    SizedBox(height: compact ? 24 : 34),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
