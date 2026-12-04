import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/core/tv_ui/tv_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SPEC-017 TV Material 3 Parity', () {
    testWidgets('Theme 为 TvText 提供统一颜色与排版', (tester) async {
      final theme = TvMaterialThemeData.dark.copyWith(
        colorScheme: TvMaterialColorScheme.dark.copyWithForTest(
          primary: const Color(0xFF00AAFF),
          onSurface: const Color(0xFFF0F0F0),
        ),
      );

      await tester.pumpWidget(
        TvMaterialTheme(
          data: theme,
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: TvText('TV Headline', role: TvTextRole.headline),
          ),
        ),
      );

      final text = tester.widget<Text>(find.text('TV Headline'));
      expect(text.style?.fontSize, theme.typography.headlineSmall.fontSize);
      expect(text.style?.color, theme.colorScheme.onSurface);
    });

    testWidgets('Surface 非交互不进入焦点，交互 Surface 聚焦后缩放', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: const Scaffold(
            body: TvColumn(
              children: [
                TvSurface(child: Text('Static')),
                TvClickableSurface(
                  stableKey: 'material.surface',
                  autofocus: true,
                  child: SizedBox(width: 120, height: 60),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byType(TvFocusable), findsOneWidget);
      final scaleFinder = find.descendant(
        of: find.byType(TvClickableSurface),
        matching: find.byType(AnimatedScale),
      );
      expect(tester.widget<AnimatedScale>(scaleFinder).scale, greaterThan(1));
    });

    testWidgets('Button 支持遥控器 Select 与 Disabled 禁用态', (tester) async {
      var clicks = 0;
      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: TvColumn(
              children: [
                TvButton(
                  stableKey: 'material.button.enabled',
                  autofocus: true,
                  onClick: () => clicks++,
                  child: const Text('播放'),
                ),
                const TvButton(
                  stableKey: 'material.button.disabled',
                  enabled: false,
                  child: Text('不可用'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      expect(clicks, 1);

      final disabled = tester.widget<TvButton>(
        find.widgetWithText(TvButton, '不可用'),
      );
      expect(disabled.enabled, isFalse);
    });

    testWidgets('Outlined、Text、Wide 与 Icon 按钮变体均可渲染', (tester) async {
      var iconClicks = 0;
      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: TvColumn(
              children: [
                TvOutlinedButton(
                  stableKey: 'material.button.outlined',
                  child: const Text('Outlined'),
                ),
                TvTextButton(
                  stableKey: 'material.button.text',
                  child: const Text('Text'),
                ),
                TvWideButton(
                  stableKey: 'material.button.wide',
                  child: const Text('Wide'),
                ),
                TvIconButton(
                  stableKey: 'material.button.icon',
                  icon: const Icon(Icons.play_arrow),
                  onClick: () => iconClicks++,
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Outlined'), findsOneWidget);
      expect(find.text('Text'), findsOneWidget);
      expect(find.text('Wide'), findsOneWidget);
      expect(find.byIcon(Icons.play_arrow), findsOneWidget);

      await tester.tap(find.byIcon(Icons.play_arrow));
      await tester.pump();
      expect(iconClicks, 1);
    });

    testWidgets('Card 变体渲染插槽并保持可点击焦点', (tester) async {
      var clicked = false;
      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: ListView(
              children: [
                TvClassicCard(
                  stableKey: 'material.card.classic',
                  autofocus: true,
                  image: const ColoredBox(color: Colors.black),
                  title: const Text('Classic title'),
                  subtitle: const Text('Classic subtitle'),
                  onClick: () => clicked = true,
                ),
                const TvCompactCard(
                  stableKey: 'material.card.compact',
                  image: ColoredBox(color: Colors.black),
                  title: Text('Compact title'),
                ),
                const TvWideClassicCard(
                  stableKey: 'material.card.wide',
                  image: ColoredBox(color: Colors.black),
                  title: Text('Wide title'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('Classic title'), findsOneWidget);
      expect(find.text('Compact title'), findsOneWidget);
      expect(find.text('Wide title'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      expect(clicked, isTrue);
    });

    testWidgets('ListItem 与 DenseListItem 提供标准插槽', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TvColumn(
              children: [
                TvListItem(
                  stableKey: 'material.list.normal',
                  leading: const Icon(Icons.play_arrow),
                  headline: const Text('Headline'),
                  supportingText: const Text('Supporting'),
                  trailing: const Icon(Icons.chevron_right),
                ),
                TvDenseListItem(
                  stableKey: 'material.list.dense',
                  headline: const Text('Dense'),
                  supportingText: const Text('Dense supporting'),
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Headline'), findsOneWidget);
      expect(find.text('Supporting'), findsOneWidget);
      expect(find.text('Dense'), findsOneWidget);
      expect(find.text('Dense supporting'), findsOneWidget);
    });

    testWidgets('TabRow 左右遍历后 Select 更新选中 Tab', (tester) async {
      var selectedIndex = 0;

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: StatefulBuilder(
            builder: (context, setState) {
              return Scaffold(
                body: TvTabRow(
                  stableKey: 'material.tabs',
                  tabs: const [
                    TvTabData(label: '推荐'),
                    TvTabData(label: '热门'),
                    TvTabData(label: '直播'),
                  ],
                  selectedIndex: selectedIndex,
                  autofocus: true,
                  onTabSelected: (index) =>
                      setState(() => selectedIndex = index),
                ),
              );
            },
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();

      expect(selectedIndex, 1);
    });

    testWidgets('Carousel 状态翻页、clamp 与手动切页', (tester) async {
      final state = TvCarouselState();
      addTearDown(state.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TvCarousel(
              state: state,
              itemCount: 3,
              autoScrollDuration: Duration.zero,
              itemBuilder: (context, index) =>
                  Center(child: Text('Slide $index')),
            ),
          ),
        ),
      );
      await tester.pump();

      state.updateCurrentPage(99, itemCount: 3);
      expect(state.currentPage, 2);

      state.updateCurrentPage(0, itemCount: 3);
      await tester.pump();
      final animate = state.animateToPage(1, itemCount: 3);
      await tester.pumpAndSettle();
      await animate;

      expect(state.currentPage, greaterThan(0));
      expect(find.text('Slide 1'), findsOneWidget);
    });

    testWidgets('Carousel 自动轮播并在卸载时取消 Timer', (tester) async {
      final state = TvCarouselState();
      addTearDown(state.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TvCarousel(
              state: state,
              itemCount: 3,
              autoScrollDuration: const Duration(milliseconds: 200),
              itemBuilder: (context, index) =>
                  Center(child: Text('Auto $index')),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.pump(const Duration(milliseconds: 220));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(state.currentPage, greaterThan(0));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });
}

extension on TvMaterialColorScheme {
  TvMaterialColorScheme copyWithForTest({Color? primary, Color? onSurface}) {
    return TvMaterialColorScheme(
      primary: primary ?? this.primary,
      onPrimary: onPrimary,
      surface: surface,
      onSurface: onSurface ?? this.onSurface,
      surfaceVariant: surfaceVariant,
      onSurfaceVariant: onSurfaceVariant,
      outline: outline,
      focus: focus,
      disabledContainer: disabledContainer,
      disabledContent: disabledContent,
    );
  }
}
