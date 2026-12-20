import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';

import 'core/services/codec_capability_service.dart';
import 'core/services/display_capability_service.dart';
import 'core/services/splash_preload_service.dart';
import 'core/services/tv_focus_tracker.dart';
import 'core/services/tv_ime_service.dart';
import 'core/services/tv_log_service.dart';
import 'core/storage/storage_service.dart';
import 'core/theme/tv_theme.dart';
import 'core/tv_focus/tv_focus.dart';
import 'core/tv_ui/material/tv_material_theme.dart';
import 'features/main/presentation/providers/nav_rail_focus_provider.dart';
import 'features/splash/presentation/widgets/tv_splash_page.dart';
import 'native/method_channel_tv_ime_gateway.dart';
import 'router/app_router.dart';
import 'router/route_paths.dart';
import 'widgets/tv_status_view.dart';
import 'widgets/tv_debug_remote_overlay.dart';

void main() {
  final widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);
  runApp(const _BiliTvBootstrap());
  FlutterNativeSplash.remove();
}

class _BootstrapDependencies {
  final StorageService storage;
  final DisplayHdrCapability display;
  final DeviceCodecCapability codec;

  const _BootstrapDependencies({required this.storage, required this.display, required this.codec});
}

class _BiliTvBootstrap extends StatefulWidget {
  const _BiliTvBootstrap();

  @override
  State<_BiliTvBootstrap> createState() => _BiliTvBootstrapState();
}

class _BiliTvBootstrapState extends State<_BiliTvBootstrap> {
  static const _minimumSplashDuration = Duration(milliseconds: 1200);

  _BootstrapDependencies? _dependencies;
  PreloadedSplashConfig? _preloadedSplash;
  Object? _error;
  bool _initializing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initialize();
    });
  }

  Future<void> _initialize() async {
    if (_initializing) return;
    final stopwatch = Stopwatch()..start();
    setState(() {
      _initializing = true;
      _error = null;
    });

    try {
      final storageFuture = StorageService.init();
      final displayFuture = DisplayCapabilityService.detect();
      final codecFuture = CodecCapabilityService.detect();

      await TvLogService.init();
      TvFocusTracker.init();
      PaintingBinding.instance.imageCache.maximumSize = 120;
      PaintingBinding.instance.imageCache.maximumSizeBytes = 80 * 1024 * 1024;

      final storage = await storageFuture;
      final cachedSplash = SplashPreloadService.loadValidCached(storage);
      if (mounted && cachedSplash != null) {
        setState(() {
          _preloadedSplash = cachedSplash;
        });
      }
      final display = await displayFuture;
      final codec = await codecFuture;

      final remaining = _minimumSplashDuration - stopwatch.elapsed;
      if (remaining > Duration.zero) {
        await Future<void>.delayed(remaining);
      }
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;

      setState(() {
        _dependencies = _BootstrapDependencies(storage: storage, display: display, codec: codec);
        _initializing = false;
      });
    } catch (error, stack) {
      debugPrint('[Bootstrap] 全局初始化失败: $error\n$stack');
      if (!mounted) return;
      setState(() {
        _error = error;
        _initializing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final dependencies = _dependencies;
    if (dependencies != null) {
      return ProviderScope(
        key: const ValueKey('bootstrap.app'),
        overrides: [
          storageServiceProvider.overrideWithValue(dependencies.storage),
          rawDisplayCapabilityProvider.overrideWithValue(dependencies.display),
          codecCapabilityProvider.overrideWithValue(dependencies.codec),
          tvImeGatewayProvider.overrideWithValue(const MethodChannelTvImeGateway()),
        ],
        child: const BiliTvApp(),
      );
    }

    if (_error != null) {
      return MaterialApp(
        key: const ValueKey('bootstrap.error'),
        debugShowCheckedModeBanner: false,
        theme: TvTheme.darkTheme,
        builder: (context, child) => TvMaterialTheme(
          data: TvTheme.materialTheme,
          child: TvFocusRoot(child: child ?? const SizedBox.shrink()),
        ),
        home: Scaffold(
          backgroundColor: const Color(0xFF08090D),
          body: SafeArea(
            child: TvErrorView(error: '启动初始化失败，请重试\n$_error', onRetry: _initialize),
          ),
        ),
      );
    }

    return MaterialApp(
      key: const ValueKey('bootstrap.splash'),
      debugShowCheckedModeBanner: false,
      theme: TvTheme.darkTheme,
      builder: (context, child) =>
          TvMaterialTheme(data: TvTheme.materialTheme, child: child ?? const SizedBox.shrink()),
      home: TvSplashPage(preloadedSplash: _preloadedSplash),
    );
  }
}

/// TV 应用入口组件
class BiliTvApp extends ConsumerStatefulWidget {
  const BiliTvApp({super.key});

  @override
  ConsumerState<BiliTvApp> createState() => _BiliTvAppState();
}

class _BiliTvAppState extends ConsumerState<BiliTvApp> {
  @override
  void initState() {
    super.initState();
    // 启动进入主界面后在后台静默预加载最新官方品牌 / 节日闪屏，供下次冷启动 0ms 渲染
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(splashPreloadServiceProvider).refreshAndPreload());
    });
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);

    TvFocusTracker.lostFocusRecoverCallback = () {
      final path = router.routerDelegate.currentConfiguration.uri.path;
      if (!path.startsWith('/player') &&
          !path.startsWith('/bangumi/player') &&
          !path.startsWith('/live/player')) {
        if (ref.read(navRailFocusServiceProvider).focusContent()) return;
        TvFocusCoordinator.instance.focusTo(_navIdForPath(path));
      }
    };

    return MaterialApp.router(
      title: '哔哩哔哩TV',
      debugShowCheckedModeBanner: false,
      theme: TvTheme.darkTheme,
      themeAnimationStyle: AnimationStyle.noAnimation,
      routerConfig: router,
      builder: (context, child) {
        return TvMaterialTheme(
          data: TvTheme.materialTheme,
          child: TvFocusRoot(
            onFocusChange: (node) {
              TvFocusTracker.logFocus(node);
            },
            child: TvDebugRemoteOverlay(child: child ?? const SizedBox.shrink()),
          ),
        );
      },
    );
  }
}

TvFocusId _navIdForPath(String path) {
  if (path == RoutePaths.search) return TvFocusId.topSearch;
  if (path == RoutePaths.user) return TvFocusId.topHistory;
  if (path == RoutePaths.settings) return TvFocusId.topAvatar;
  if (path == RoutePaths.live) return TvFocusId.navLive;
  if (path == RoutePaths.popular) return TvFocusId.navPopular;
  if (path == RoutePaths.channel || path == RoutePaths.partition) {
    return TvFocusId.navChannel;
  }
  if (path == RoutePaths.dynamics) return TvFocusId.navDynamics;
  if (path == RoutePaths.bangumi) return TvFocusId.navBangumi;
  if (path == RoutePaths.cinema) return TvFocusId.navCinema;
  return TvFocusId.navRecommend;
}
