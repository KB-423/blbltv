import 'package:bili_tv/core/theme/tv_design_system.dart';
import 'package:bili_tv/core/theme/tv_theme.dart';
import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/core/tv_ui/tv_ui.dart';
import 'package:bili_tv/features/home/presentation/widgets/tv_video_card.dart';
import 'package:bili_tv/features/user/presentation/providers/user_content_provider.dart';
import 'package:bili_tv/features/user/presentation/widgets/tv_history_tab.dart';
import 'package:bili_tv/models/user/user_history_model.dart';
import 'package:bili_tv/models/video/video_item_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('buttons use pills while cards keep the unified card radius', () {
    const tokens = TvDesignSystem.dark;
    final theme = TvTheme.materialTheme;

    for (final variant in TvButtonVariant.values) {
      expect(TvButtonDefaults.style(theme, variant).shape, tokens.pillRadius);
    }
    expect(TvCardDefaults.style(theme).shape, tokens.cardRadius);
    expect(theme.shapes.pill, tokens.pillRadius);
    expect(theme.shapes.small, tokens.cardRadius);
    expect(theme.shapes.medium, tokens.cardRadius);
    expect(theme.shapes.large, tokens.cardRadius);
  });

  testWidgets('F focus card resolves to warm paper and dark content', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final focusNode = FocusNode(debugLabel: 'soft-editorial-card');
    addTearDown(focusNode.dispose);
    const tokens = TvDesignSystem.dark;

    await tester.pumpWidget(
      MaterialApp(
        theme: TvTheme.darkTheme,
        builder: (context, child) => TvMaterialTheme(
          data: TvTheme.materialTheme,
          child: TvFocusRoot(child: child ?? const SizedBox.shrink()),
        ),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              height: 260,
              child: TvVideoCard(
                video: const VideoItemModel(
                  bvid: 'BVSoftEditorial',
                  title: '统一焦点卡片',
                  pic: '',
                  owner: VideoOwner(name: '测试创作者'),
                ),
                focusNode: focusNode,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final surface = tester.widget<TvMaterialInteractiveSurface>(
      find.byType(TvMaterialInteractiveSurface),
    );
    expect(surface.style.containerColor.a, 0);
    expect(surface.style.focusedContainerColor, tokens.focusFill);
    expect(surface.style.shape, tokens.cardRadius);
    expect(
      find.ancestor(
        of: find.byType(TvMaterialInteractiveSurface),
        matching: find.byType(ClipRRect),
      ),
      findsNothing,
    );

    Color? resolvedCardColor() {
      final paragraph = tester.renderObject<RenderParagraph>(find.text('统一焦点卡片'));
      return paragraph.text.style?.color;
    }

    expect(resolvedCardColor(), tokens.textPrimary);

    focusNode.requestFocus();
    await tester.pump();

    expect(resolvedCardColor(), tokens.canvas);
    expect(focusNode.hasFocus, isTrue);
  });

  testWidgets('history uses one focusable full-width row per video', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final history = [
      const UserHistoryItem(
        bvid: 'BVHistoryOne',
        title: '历史节目一',
        cover: '',
        duration: 600,
        progress: 120,
        authorName: '创作者甲',
        viewAt: 1760000000,
      ),
      const UserHistoryItem(
        bvid: 'BVHistoryTwo',
        title: '历史节目二',
        cover: '',
        duration: 900,
        progress: 450,
        authorName: '创作者乙',
        viewAt: 1760003600,
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [userHistoryProvider.overrideWith((ref) => Future.value(history))],
        child: MaterialApp(
          theme: TvTheme.darkTheme,
          builder: (context, child) => TvMaterialTheme(
            data: TvTheme.materialTheme,
            child: TvFocusRoot(child: child ?? const SizedBox.shrink()),
          ),
          home: const Scaffold(body: TvHistoryTab()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.byType(TvLazyVerticalGrid), findsNothing);
    final rows = tester
        .widgetList<TvMaterialInteractiveSurface>(
          find.byWidgetPredicate(
            (widget) =>
                widget is TvMaterialInteractiveSurface &&
                widget.stableKey.startsWith('user.history.'),
          ),
        )
        .toList();
    expect(rows, hasLength(2));
    expect(rows.first.focusNode, isNotNull);
    expect(rows.last.focusNode, isNotNull);
    expect(rows.first.focusNode, isNot(same(rows.last.focusNode)));
    rows.first.focusNode!.requestFocus();
    await tester.pump();
    expect(rows.first.focusNode!.hasFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();

    expect(rows.first.focusNode!.hasFocus, isFalse);
    expect(rows.last.focusNode!.hasFocus, isTrue);
    expect(find.text('看到 20%'), findsOneWidget);
    expect(find.text('看到 50%'), findsOneWidget);
  });
}
