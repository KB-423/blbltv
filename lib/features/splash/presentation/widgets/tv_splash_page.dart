import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../../core/services/splash_preload_service.dart';

/// 原生图标启动页之后的 Flutter 品牌启动页。
///
/// - 默认展示最新官方 2233 娘插画居中 + 底部粉色 `bilibili` 字标；
/// - 若已预加载官方节日/品牌闪屏（来自 `/x/v2/splash/brand/list`），支持半屏与全屏节日模式零延迟渲染；
/// - 该页面不获取焦点，全局初始化完成后由上层切换到应用主页。
class TvSplashPage extends StatefulWidget {
  final bool reduceMotion;
  final PreloadedSplashConfig? preloadedSplash;

  const TvSplashPage({
    super.key,
    this.reduceMotion = false,
    this.preloadedSplash,
  });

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
    _wordmarkOffset = Tween<Offset>(
      begin: const Offset(0, 0.18),
      end: Offset.zero,
    ).animate(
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

  Widget _buildWordmark(double width) {
    final preloaded = widget.preloadedSplash;
    if (preloaded != null && preloaded.hasValidLogoFile) {
      return Image.file(
        File(preloaded.logoFilePath!),
        width: width,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        semanticLabel: 'bilibili',
        errorBuilder: (_, _, _) => _buildBundledWordmark(width),
      );
    }
    return _buildBundledWordmark(width);
  }

  Widget _buildBundledWordmark(double width) {
    return Image.asset(
      'assets/brand/bilibili_wordmark.png',
      width: width,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      semanticLabel: 'bilibili',
    );
  }

  Widget _buildHalfArtwork(double maxHeight, double maxWidth) {
    final preloaded = widget.preloadedSplash;
    if (preloaded != null && preloaded.isValidAt(DateTime.now())) {
      return Image.file(
        File(preloaded.thumbFilePath),
        height: maxHeight,
        width: maxWidth,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        semanticLabel: preloaded.thumbName.isNotEmpty
            ? preloaded.thumbName
            : '哔哩哔哩 22 娘和 33 娘',
        errorBuilder: (_, _, _) => _buildBundledArtwork(maxHeight, maxWidth),
      );
    }
    return _buildBundledArtwork(maxHeight, maxWidth);
  }

  Widget _buildBundledArtwork(double maxHeight, double maxWidth) {
    return Image.asset(
      'assets/brand/bilibili_splash_2233.png',
      height: maxHeight,
      width: maxWidth,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      semanticLabel: '哔哩哔哩 22 娘和 33 娘',
    );
  }

  @override
  Widget build(BuildContext context) {
    final preloaded = widget.preloadedSplash;
    final isFullScreenFestival =
        preloaded != null &&
        preloaded.isFullScreen &&
        preloaded.isValidAt(DateTime.now());

    return ExcludeFocus(
      child: Semantics(
        container: true,
        label: '哔哩哔哩正在启动',
        child: isFullScreenFestival
            ? _buildFullScreenSplash(preloaded)
            : _buildHalfScreenSplash(),
      ),
    );
  }

  Widget _buildFullScreenSplash(PreloadedSplashConfig preloaded) {
    return ColoredBox(
      color: Colors.black,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 900;
          final wordmarkWidth = (constraints.maxWidth * 0.09)
              .clamp(compact ? 104.0 : 124.0, 176.0)
              .toDouble();
          return Stack(
            fit: StackFit.expand,
            children: [
              FadeTransition(
                opacity: _characterOpacity,
                child: Image.file(
                  File(preloaded.thumbFilePath),
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.high,
                  errorBuilder: (_, _, _) => _buildHalfScreenSplash(),
                ),
              ),
              if (preloaded.showLogo)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: compact ? 24 : 36,
                  child: Center(
                    child: FadeTransition(
                      opacity: _wordmarkOpacity,
                      child: SlideTransition(
                        position: _wordmarkOffset,
                        child: _buildWordmark(wordmarkWidth),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHalfScreenSplash() {
    return ColoredBox(
      color: Colors.white,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 900;
            final characterMaxHeight = (constraints.maxHeight * 0.62)
                .clamp(240.0, 520.0)
                .toDouble();
            final characterMaxWidth = (constraints.maxWidth * 0.45)
                .clamp(compact ? 300.0 : 380.0, 600.0)
                .toDouble();
            final wordmarkWidth = (constraints.maxWidth * 0.08)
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
                        child: _buildHalfArtwork(
                          characterMaxHeight,
                          characterMaxWidth,
                        ),
                      ),
                    ),
                  ),
                ),
                if (widget.preloadedSplash?.showLogo ?? true)
                  FadeTransition(
                    opacity: _wordmarkOpacity,
                    child: SlideTransition(
                      position: _wordmarkOffset,
                      child: _buildWordmark(wordmarkWidth),
                    ),
                  ),
                SizedBox(height: compact ? 24 : 34),
              ],
            );
          },
        ),
      ),
    );
  }
}
