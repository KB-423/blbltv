import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart';

import 'core/services/codec_capability_service.dart';
import 'core/services/display_capability_service.dart';
import 'core/services/tv_focus_tracker.dart';
import 'core/services/tv_log_service.dart';
import 'core/storage/storage_service.dart';
import 'core/theme/tv_theme.dart';
import 'core/tv_focus/tv_focus.dart';
import 'router/app_router.dart';
import 'widgets/tv_debug_remote_overlay.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await TvLogService.init();
  TvFocusTracker.init();
  MediaKit.ensureInitialized();

  PaintingBinding.instance.imageCache.maximumSize = 120;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 80 * 1024 * 1024;

  final storageService = await StorageService.init();
  final displayCapability = await DisplayCapabilityService.detect();
  final codecCapability = await CodecCapabilityService.detect();

  runApp(
    ProviderScope(
      overrides: [
        storageServiceProvider.overrideWithValue(storageService),
        rawDisplayCapabilityProvider.overrideWithValue(displayCapability),
        codecCapabilityProvider.overrideWithValue(codecCapability),
      ],
      child: const BiliTvApp(),
    ),
  );
}

/// TV 应用入口组件
class BiliTvApp extends ConsumerWidget {
  const BiliTvApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    TvFocusTracker.lostFocusRecoverCallback = () {
      final path = router.routerDelegate.currentConfiguration.uri.path;
      if (!path.startsWith('/player') &&
          !path.startsWith('/bangumi/player') &&
          !path.startsWith('/live/player')) {
        TvFocusCoordinator.instance.focusTo(_navIdForPath(path));
      }
    };

    return MaterialApp.router(
      title: 'Bili for TV',
      debugShowCheckedModeBanner: false,
      theme: TvTheme.darkTheme,
      routerConfig: router,
      builder: (context, child) {
        return TvFocusRoot(
          onFocusChange: (node) {
            TvFocusTracker.logFocus(node);
          },
          child: TvDebugRemoteOverlay(
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
    );
  }
}

TvFocusId _navIdForPath(String path) {
  if (path == '/live') return TvFocusId.navLive;
  if (path == '/popular') return TvFocusId.navPopular;
  if (path == '/channel' || path == '/partition') return TvFocusId.navChannel;
  if (path == '/bangumi') return TvFocusId.navBangumi;
  return TvFocusId.navRecommend;
}
