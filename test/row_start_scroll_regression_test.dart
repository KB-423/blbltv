import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/features/bangumi/data/models/bangumi_season_model.dart';
import 'package:bili_tv/features/bangumi/presentation/providers/bangumi_provider.dart';
import 'package:bili_tv/features/bangumi/presentation/providers/cinema_provider.dart';
import 'package:bili_tv/features/bangumi/presentation/screens/tv_bangumi_screen.dart';
import 'package:bili_tv/features/bangumi/presentation/screens/tv_cinema_screen.dart';

class _FakeBangumiNotifier extends BangumiNotifier {
  @override
  BangumiState build() {
    return BangumiState(
      isLoading: false,
      seasons: List.generate(
        25,
        (i) => BangumiSeasonModel(
          seasonId: 1000 + i,
          title: '超长番剧测试标题第$i部：这是一个必然换行的两行标题名称',
          cover: '',
          indexShow: '更新至第12话',
          score: '9.8',
        ),
      ),
    );
  }
}

class _FakeCinemaNotifier extends CinemaNotifier {
  @override
  CinemaState build() {
    return CinemaState(
      isLoading: false,
      shelves: List.generate(
        4,
        (s) => CinemaShelf(
          id: 'shelf_$s',
          title: s == 0 ? '当前热播' : '精选板块 $s',
          items: List.generate(
            6,
            (i) => BangumiSeasonModel(
              seasonId: 2000 + s * 10 + i,
              title: '影视作品 $s-$i',
              cover: '',
              indexShow: 'HD',
            ),
          ),
        ),
      ),
    );
  }
}

void main() {
  testWidgets(
    'Bangumi row-top scroll completely scrolls out previous row multi-line title',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [bangumiFeedProvider.overrideWith(_FakeBangumiNotifier.new)],
          child: MaterialApp(
            builder: TvFocusRoot.wrap(),
            home: const Scaffold(
              body: Column(
                children: [
                  SizedBox(height: 64),
                  Expanded(child: TvBangumiScreen()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      final gridRect = tester.getRect(find.byType(GridView));
      expect(
        find.ancestor(of: find.byType(GridView), matching: find.byType(ClipRect)),
        findsWidgets,
      );

      TvFocusRuntime.current?.focusTargetByKey('bangumi.card.1000');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      final initialRow0TitleRect = tester.getRect(
        find.text('超长番剧测试标题第0部：这是一个必然换行的两行标题名称'),
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(TvFocusRuntime.current?.currentTargetKey, 'bangumi.card.1005');
      // 第 1 行应精准对齐到首行相同纵坐标，第 0 行多行标题完整滚出视窗顶边之上
      final row1TitleRect = tester.getRect(
        find.text('超长番剧测试标题第5部：这是一个必然换行的两行标题名称'),
      );
      expect(row1TitleRect.top, moreOrLessEquals(initialRow0TitleRect.top, epsilon: 1.5));

      final row0TitleFinder = find.text('超长番剧测试标题第0部：这是一个必然换行的两行标题名称');
      if (row0TitleFinder.evaluate().isNotEmpty) {
        expect(tester.getRect(row0TitleFinder).bottom, lessThanOrEqualTo(gridRect.top));
      }
    },
  );

  testWidgets(
    'Cinema shelf-top scroll keeps shelf titles unclipped when moving Down and back Up',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [cinemaProvider.overrideWith(_FakeCinemaNotifier.new)],
          child: MaterialApp(
            builder: TvFocusRoot.wrap(),
            home: const Scaffold(
              body: Column(
                children: [
                  SizedBox(height: 64),
                  Expanded(child: TvCinemaScreen()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      final outerFinder = find.byWidgetPredicate(
        (w) => w is ListView && w.scrollDirection == Axis.vertical,
      );
      final outerList = tester.widget<ListView>(outerFinder);
      final outerRect = tester.getRect(outerFinder);
      expect(
        find.ancestor(of: outerFinder, matching: find.byType(ClipRect)),
        findsWidgets,
      );

      TvFocusRuntime.current?.focusTargetByKey('cinema.shelf_0.2000');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      final initialTitle0Rect = tester.getRect(find.text('当前热播'));
      expect(initialTitle0Rect.top, greaterThanOrEqualTo(outerRect.top + 10));

      // 下移至第 2 个板块：「精选板块 1」标题必须完整露在视窗顶部安全区内
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(TvFocusRuntime.current?.currentTargetKey, 'cinema.shelf_1.2010');
      final title1Rect = tester.getRect(find.text('精选板块 1'));
      expect(title1Rect.top, moreOrLessEquals(initialTitle0Rect.top, epsilon: 1.5));

      // 上移返回首板块：「当前热播」必须完整回归 offset=0、零遮挡
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(TvFocusRuntime.current?.currentTargetKey, 'cinema.shelf_0.2000');
      expect(outerList.controller!.offset, moreOrLessEquals(0.0, epsilon: 0.5));
      final restoredTitle0Rect = tester.getRect(find.text('当前热播'));
      expect(restoredTitle0Rect.top, moreOrLessEquals(initialTitle0Rect.top, epsilon: 1.5));
    },
  );
}
