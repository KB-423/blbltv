import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/features/splash/presentation/widgets/tv_splash_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Flutter Splash 显示 2233 娘和底部字标且不获取焦点', (tester) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(builder: TvFocusRoot.wrap(), home: const TvSplashPage()),
    );
    await tester.pump(const Duration(milliseconds: 360));

    final characterFinder = find.byWidgetPredicate(
      (widget) =>
          widget is Image &&
          widget.image is AssetImage &&
          (widget.image as AssetImage).assetName ==
              'assets/brand/bilibili_splash_2233.png',
    );
    final wordmarkFinder = find.byWidgetPredicate(
      (widget) =>
          widget is Image &&
          widget.image is AssetImage &&
          (widget.image as AssetImage).assetName ==
              'assets/brand/bilibili_wordmark.png',
    );

    expect(characterFinder, findsOneWidget);
    expect(wordmarkFinder, findsOneWidget);
    expect(tester.widget<Image>(characterFinder).width, lessThanOrEqualTo(600));
    expect(tester.widget<Image>(wordmarkFinder).width, lessThanOrEqualTo(160));
    expect(find.byType(ExcludeFocus), findsOneWidget);
    expect(find.byType(TvFocusable), findsNothing);
  });
}
