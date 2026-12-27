import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bili_tv/core/tv_ui/tv_ui.dart';
import 'package:bili_tv/features/main/presentation/widgets/global_tv_video_surface.dart';

class _OverlayHarness extends StatefulWidget {
  const _OverlayHarness({super.key});

  @override
  State<_OverlayHarness> createState() => _OverlayHarnessState();
}

class _OverlayHarnessState extends State<_OverlayHarness> {
  final FocusNode focusNode = FocusNode(debugLabel: 'OverlayTestFocus');
  bool visible = true;

  void setVisible(bool value) {
    setState(() => visible = value);
  }

  @override
  void dispose() {
    focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Colors.black),
            TvAnimatedOverlaySwitcher(
              visible: visible,
              debugKey: 'test.overlay',
              duration: const Duration(milliseconds: 220),
              child: Focus(
                key: const ValueKey('overlay-content'),
                focusNode: focusNode,
                child: const ColoredBox(color: Colors.black54),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScrimHarness extends StatelessWidget {
  final bool showScrim;

  const _ScrimHarness({required this.showScrim});

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      child: MaterialApp(home: GlobalTvVideoSurface(showScrim: showScrim)),
    );
  }
}

void main() {
  testWidgets('overlay exit excludes focus while animating then unmounts', (tester) async {
    final harnessKey = GlobalKey<_OverlayHarnessState>();
    await tester.pumpWidget(MaterialApp(home: _OverlayHarness(key: harnessKey)));
    await tester.pump();

    final state = harnessKey.currentState!;
    state.focusNode.requestFocus();
    await tester.pump();
    expect(state.focusNode.hasFocus, isTrue);

    state.setVisible(false);
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.byKey(const ValueKey('overlay-content')), findsOneWidget);
    expect(
      find.ancestor(
        of: find.byKey(const ValueKey('overlay-content')),
        matching: find.byType(ExcludeFocus),
      ),
      findsWidgets,
    );

    await tester.pump(const Duration(milliseconds: 260));
    expect(find.byKey(const ValueKey('overlay-content')), findsNothing);
  });

  testWidgets('video rail scrim follows explicit visibility state', (tester) async {
    await tester.pumpWidget(const _ScrimHarness(showScrim: false));
    await tester.pump();

    final scrimFinder = find.byKey(const ValueKey('global.video.surface.scrim'));
    expect(tester.widget<TvPassiveOverlay>(scrimFinder).visible, isFalse);
    var scrimOpacity = tester.widget<AnimatedOpacity>(
      find.descendant(of: scrimFinder, matching: find.byType(AnimatedOpacity)),
    );
    expect(scrimOpacity.opacity, 0.0);

    await tester.pumpWidget(const _ScrimHarness(showScrim: true));
    await tester.pump();
    expect(tester.widget<TvPassiveOverlay>(scrimFinder).visible, isTrue);
    scrimOpacity = tester.widget<AnimatedOpacity>(
      find.descendant(of: scrimFinder, matching: find.byType(AnimatedOpacity)),
    );
    expect(scrimOpacity.opacity, 1.0);
  });
}
