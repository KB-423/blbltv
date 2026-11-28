import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bili_tv/core/player/global_player_manager.dart';
import 'package:bili_tv/core/storage/storage_service.dart';
import 'package:bili_tv/widgets/tv_hdr_switching_overlay.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GlobalPlayerManager.debugDisableNativeChannel = true;
  });

  tearDownAll(() {
    GlobalPlayerManager.debugDisableNativeChannel = false;
  });

  group('HDR SurfaceView 与黑底扫光切换动效测试', () {
    testWidgets('TvHdrSwitchingOverlay 渲染黑底、字体及斜向扫描线 ShaderMask',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: TvHdrSwitchingOverlay(
              visible: true,
              label: 'HDR 切换中',
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('HDR 切换中'), findsNWidgets(2));
      expect(find.text('正在切换高动态范围显示'), findsOneWidget);
      expect(find.byType(ShaderMask), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);

      final coloredBox = tester.widget<ColoredBox>(
        find.descendant(
          of: find.byType(TvHdrSwitchingOverlay),
          matching: find.byType(ColoredBox),
        ).first,
      );
      expect(coloredBox.color, Colors.black);

      // 推进动画帧验证斜向扫描线重绘无异常
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));

      // 隐藏后不再渲染扫描内容
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: TvHdrSwitchingOverlay(
              visible: false,
              label: 'HDR 切换中',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final animatedOpacity = tester.widget<AnimatedOpacity>(
        find.byType(AnimatedOpacity),
      );
      expect(animatedOpacity.opacity, 0.0);
    });

    test('GlobalPlayerManager.mountMedia 支持按需激活 HDR 标记与复位状态机',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(StorageService(prefs)),
        ],
      );

      final manager = container.read(globalPlayerManagerProvider.notifier);

      expect(container.read(globalPlayerManagerProvider).isHdrSurfaceActive,
          isFalse);
      expect(container.read(globalPlayerManagerProvider).isHdrSwitching, isFalse);

      final epoch = await manager.bindOwner('player:BV1hdrTest');
      await manager.mountMedia(
        ownerId: 'player:BV1hdrTest',
        epoch: epoch,
        videoUrl: 'https://example.com/hdr.m4s',
        useHdr: true,
        hdrLabel: '杜比视界 切换中',
      );
      expect(container.read(globalPlayerManagerProvider).isHdrSurfaceActive,
          isTrue);
      expect(container.read(globalPlayerManagerProvider).isHdrSwitching, isFalse);

      await manager.mountMedia(
        ownerId: 'player:BV1hdrTest',
        epoch: epoch,
        videoUrl: 'https://example.com/sdr.m4s',
        useHdr: false,
      );
      expect(container.read(globalPlayerManagerProvider).isHdrSurfaceActive,
          isFalse);

      container.dispose();
    });
  });
}
