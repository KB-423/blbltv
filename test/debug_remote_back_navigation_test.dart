import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/widgets/tv_debug_remote_overlay.dart';

void main() {
  testWidgets(
    'tablet remote back enters TvBackRoot on a shell-style root route',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      var unhandledBackCount = 0;
      final navigatorKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigatorKey,
          builder: TvFocusRoot.wrap(
            childBuilder: (context, child) => TvDebugRemoteOverlay(
              navigatorKey: navigatorKey,
              child: child ?? const SizedBox.shrink(),
            ),
          ),
          home: TvBackRoot(
            allowNativePopWhenUnhandled: false,
            onUnhandledBack: () {
              unhandledBackCount += 1;
              return true;
            },
            child: const Scaffold(body: SizedBox.expand()),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('TV 遥控器'));
      await tester.pump();
      expect(find.text('模拟 TV 遥控器'), findsOneWidget);

      await tester.tap(find.text('返回'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(unhandledBackCount, 1);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      debugDefaultTargetPlatformOverride = null;
    },
  );
}
