import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/core/tv_ui/tv_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'Strong TV-only gate snaps back unauthorized non-TV focus and stay-put lock prevents directional leak',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final tvNodeA = FocusNode(debugLabel: 'tv.a');
      final rawNonTvNode = FocusNode(debugLabel: 'raw.non_tv');
      addTearDown(() {
        tvNodeA.dispose();
        rawNonTvNode.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: Row(
              children: [
                TvClickableSurface(
                  stableKey: 'tv.a',
                  focusNode: tvNodeA,
                  child: const SizedBox(width: 160, height: 60, child: Text('TV A')),
                ),
                const SizedBox(width: 24),
                Focus(
                  focusNode: rawNonTvNode,
                  child: const SizedBox(
                    width: 160,
                    height: 60,
                    child: Text('Raw Non-TV'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      tvNodeA.requestFocus();
      await tester.pumpAndSettle();
      expect(TvFocusRuntime.current?.currentTargetKey, 'tv.a');

      // 1. Stay-put lock: pressing Right toward a raw non-TV Focus widget MUST NOT leak focus
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(TvFocusRuntime.current?.currentTargetKey, 'tv.a');
      expect(rawNonTvNode.hasFocus, isFalse);

      // 2. Strong TV-only gate: even programmatic raw focus steal snaps back to 'tv.a'
      rawNonTvNode.requestFocus();
      await tester.pump();
      await tester.pump();
      expect(TvFocusRuntime.current?.currentTargetKey, 'tv.a');
      expect(rawNonTvNode.hasFocus, isFalse);
    },
  );

  testWidgets(
    'Eligibility interceptor chain filters candidates and TvFocusRedirect.toAny selects first eligible label',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final nodeA = FocusNode(debugLabel: 'chain.a');
      addTearDown(nodeA.dispose);

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    TvFocusable(
                      stableKey: 'chain.a',
                      focusNode: nodeA,
                      focusProperties: const {
                        TraversalDirection.down: TvFocusRedirect.toAny([
                          'chain.missing',
                          'chain.c',
                        ]),
                      },
                      child: const SizedBox(width: 140, height: 50, child: Text('A')),
                    ),
                    const SizedBox(width: 20),
                    const TvFocusable(
                      stableKey: 'chain.b',
                      child: SizedBox(width: 140, height: 50, child: Text('B')),
                    ),
                    const SizedBox(width: 20),
                    const TvFocusable(
                      stableKey: 'chain.c',
                      child: SizedBox(width: 140, height: 50, child: Text('C')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );

      nodeA.requestFocus();
      await tester.pumpAndSettle();
      expect(TvFocusRuntime.current?.currentTargetKey, 'chain.a');

      // Mount an eligibility interceptor that rejects 'chain.b'
      bool rejectB(TvFocusEligibilityContext ctx) => ctx.candidateKey != 'chain.b';
      TvFocusRuntime.current!.addEligibilityInterceptor(rejectB);
      addTearDown(() {
        TvFocusRuntime.current?.removeEligibilityInterceptor(rejectB);
      });

      // Right from A skips rejected B and lands on C
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(TvFocusRuntime.current?.currentTargetKey, 'chain.c');

      // Return to A and test declarative toAny(['chain.missing', 'chain.c']) on Down
      nodeA.requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(TvFocusRuntime.current?.currentTargetKey, 'chain.c');
    },
  );

  testWidgets(
    'Strong Gate blocks occluded background TV node from stealing focus from modal overlay and pops back to origin',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final bgNode = FocusNode(debugLabel: 'bg.canvas');
      final modalNode = FocusNode(debugLabel: 'modal.btn');
      addTearDown(() {
        bgNode.dispose();
        modalNode.dispose();
      });

      bool showModal = false;
      late StateSetter setHostState;

      await tester.pumpWidget(
        MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return Scaffold(
                body: Stack(
                  children: [
                    TvFocusable(
                      stableKey: 'bg.canvas',
                      focusNode: bgNode,
                      child: const SizedBox(
                        width: 200,
                        height: 60,
                        child: Text('Background Canvas'),
                      ),
                    ),
                    if (showModal)
                      TvFocusScope(
                        stableKey: 'modal.overlay',
                        modal: true,
                        capturesFocus: true,
                        child: TvFocusable(
                          stableKey: 'modal.btn',
                          focusNode: modalNode,
                          autofocus: true,
                          child: const SizedBox(
                            width: 200,
                            height: 60,
                            child: Text('Modal Button'),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      );

      bgNode.requestFocus();
      await tester.pumpAndSettle();
      expect(TvFocusRuntime.current?.currentTargetKey, 'bg.canvas');

      // Open modal -> focus moves into modal.btn
      setHostState(() => showModal = true);
      await tester.pump();
      modalNode.requestFocus();
      await tester.pump();
      await tester.pump();
      expect(TvFocusRuntime.current?.currentTargetKey, 'modal.btn');

      // Background TV node attempts programmatic focus steal while modal is visible
      bgNode.requestFocus();
      await tester.pump();
      await tester.pump();
      expect(TvFocusRuntime.current?.currentTargetKey, 'modal.btn');
      expect(bgNode.hasFocus, isFalse);

      // Pop modal -> focus automatically restores to origin 'bg.canvas'
      setHostState(() => showModal = false);
      await tester.pumpAndSettle();
      expect(TvFocusRuntime.current?.currentTargetKey, 'bg.canvas');
    },
  );
}
