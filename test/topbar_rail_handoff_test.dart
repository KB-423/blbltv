import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bili_tv/core/storage/storage_service.dart';
import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/core/tv_ui/tv_ui.dart';
import 'package:bili_tv/features/home/presentation/providers/home_provider.dart';
import 'package:bili_tv/features/home/presentation/providers/home_state.dart';
import 'package:bili_tv/features/home/presentation/providers/recommend_player_provider.dart';
import 'package:bili_tv/features/home/presentation/providers/recommend_player_state.dart';
import 'package:bili_tv/features/home/presentation/widgets/tv_recommend_rail.dart';
import 'package:bili_tv/features/main/presentation/providers/nav_rail_focus_provider.dart';
import 'package:bili_tv/features/main/presentation/widgets/tv_top_bar.dart';
import 'package:bili_tv/features/user/presentation/providers/auth_provider.dart';
import 'package:bili_tv/features/user/presentation/providers/auth_state.dart';
import 'package:bili_tv/models/video/video_item_model.dart';
import 'package:bili_tv/router/route_paths.dart';

class _StaticAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(isCheckingLogin: false);
}

class _StaticFeedNotifier extends HomeFeedNotifier {
  @override
  HomeFeedState build() {
    return HomeFeedState(
      isLoading: false,
      videos: List.generate(
        10,
        (index) => VideoItemModel(
          id: index,
          bvid: 'BVtop$index',
          title: '焦点视频 $index',
        ),
      ),
    );
  }

  @override
  Future<void> loadMore() async {}
}

class _StaticPlayerNotifier extends RecommendPlayerNotifier {
  @override
  RecommendPlayerState build() {
    return const RecommendPlayerState(
      isLoading: false,
      currentVideo: VideoItemModel(bvid: 'BVtop5', title: '焦点视频 5'),
    );
  }

  @override
  void scheduleHoverPlay(int index) {}

  @override
  void cancelHoverPlay() {}

  @override
  void resetIdleTimer() {}
}

void main() {
  testWidgets('top bar Down never flashes through another rail card', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        storageServiceProvider.overrideWithValue(StorageService(prefs)),
        authProvider.overrideWith(_StaticAuthNotifier.new),
        homeFeedProvider.overrideWith(_StaticFeedNotifier.new),
        recommendPlayerProvider.overrideWith(_StaticPlayerNotifier.new),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: Column(
              children: [
                const TvTopHeader(currentPath: RoutePaths.home),
                const Expanded(child: TvRecommendRail()),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final cardFive = tester.widget<TvMaterialInteractiveSurface>(
      find.byWidgetPredicate(
        (widget) =>
            widget is TvMaterialInteractiveSurface &&
            widget.stableKey == 'recommend.card.BVtop5',
      ),
    );
    cardFive.focusNode!.requestFocus();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    for (var index = 4; index >= 0; index--) {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump(const Duration(milliseconds: 16));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();

    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'CategoryBarRecommendTab',
    );

    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
    final focusTrail = <String?>[
      FocusManager.instance.primaryFocus?.debugLabel,
    ];
    for (var frame = 0; frame < 24; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      focusTrail.add(FocusManager.instance.primaryFocus?.debugLabel);
    }
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(container.read(topBarDisplayModeProvider), TopBarDisplayMode.full);

    final firstRailIndex = focusTrail.indexWhere(
      (label) => label?.startsWith('RecommendRailCard_') ?? false,
    );
    expect(firstRailIndex, greaterThanOrEqualTo(0), reason: '$focusTrail');
    final railTarget = focusTrail[firstRailIndex];
    expect(railTarget, 'RecommendRailCard_BVtop0', reason: '$focusTrail');
    expect(
      focusTrail.skip(firstRailIndex).every((label) => label == railTarget),
      isTrue,
      reason: '$focusTrail',
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
