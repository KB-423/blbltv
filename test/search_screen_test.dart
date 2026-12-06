import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/models/video/video_item_model.dart';
import 'package:bili_tv/features/search/presentation/providers/search_provider.dart';
import 'package:bili_tv/features/search/presentation/providers/search_state.dart';
import 'package:bili_tv/features/search/presentation/screens/tv_search_screen.dart';
import 'package:bili_tv/core/services/tv_ime_service.dart';
import 'package:bili_tv/core/tv_ui/tv_ui.dart';
import 'package:bili_tv/features/main/presentation/widgets/tv_top_bar.dart';
import 'package:bili_tv/features/user/presentation/providers/auth_provider.dart';
import 'package:bili_tv/features/user/presentation/providers/auth_state.dart';
import 'package:bili_tv/router/route_paths.dart';

class _FakeSearchNotifier extends SearchNotifier {
  final SearchState initialState;
  int searchCallCount = 0;
  String lastQuery = '';
  int loadMoreCount = 0;

  _FakeSearchNotifier(this.initialState);

  @override
  SearchState build() => initialState;

  @override
  Future<void> search(String keyword, {String? order}) async {
    searchCallCount++;
    lastQuery = keyword;
    state = state.copyWith(
      keyword: keyword,
      hasSearched: true,
      videos: List.generate(
        8,
        (i) => VideoItemModel(
          id: i,
          bvid: 'BVsearch$i',
          title: '$keyword 结果视频 $i',
          owner: const VideoOwner(name: '测试UP主'),
          stat: const VideoStat(view: 12000),
        ),
      ),
      numPages: 3,
      numResults: 24,
      page: 1,
    );
  }

  @override
  Future<void> loadMore() async {
    loadMoreCount++;
  }
}

class _StaticAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(isCheckingLogin: false);
}

class _FakeTvImeGateway implements TvImeGateway {
  _FakeTvImeGateway({this.showResult = const TvImeShown()});

  final TvImeResult showResult;
  final StreamController<TvInlineImeEvent> _inlineController =
      StreamController<TvInlineImeEvent>.broadcast();
  int showCount = 0;
  int hideCount = 0;
  int startInlineCount = 0;
  int stopInlineCount = 0;

  void emitInline(TvInlineImeEvent event) => _inlineController.add(event);

  @override
  Stream<TvInlineImeEvent> get inlineEvents => _inlineController.stream;

  @override
  Future<TvImeResult> startInline({String initialText = ''}) async {
    startInlineCount++;
    return showResult;
  }

  @override
  Future<void> stopInline() async {
    stopInlineCount++;
  }

  @override
  Future<TvImeResult> show() async {
    showCount++;
    return showResult;
  }

  @override
  Future<TvImeResult> hide() async {
    hideCount++;
    return const TvImeHidden();
  }

  @override
  Future<TvImeResult> openDiagnostics() async {
    return const TvImeDiagnosticsOpened();
  }
}

void main() {
  testWidgets('TvSearchScreen input, hot words and video results test', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final fakeNotifier = _FakeSearchNotifier(
      const SearchState(hotWords: ['黑神话悟空', '2026新番', '4K风景演示']),
    );
    final imeGateway = _FakeTvImeGateway();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          searchProvider.overrideWith(() => fakeNotifier),
          tvImeGatewayProvider.overrideWithValue(imeGateway),
        ],
        child: MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: const TvSearchScreen(),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // 验证搜索输入框与热搜推荐词（无冗余大标题与探索占位卡片）
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('黑神话悟空'), findsOneWidget);
    expect(find.text('2026新番'), findsOneWidget);
    expect(find.text('探索精彩视频'), findsNothing);

    // 点击热搜推荐词 “黑神话悟空”
    await tester.tap(find.text('黑神话悟空'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // 验证触发了 search 并展示搜索结果 (3 列宽松大剧照布局)
    expect(fakeNotifier.searchCallCount, 1);
    expect(fakeNotifier.lastQuery, '黑神话悟空');
    expect(find.textContaining('共找到约 24 个相关视频'), findsOneWidget);
    expect(find.byType(TvLazyVerticalGrid), findsOneWidget);
    expect(find.text('黑神话悟空 结果视频 0'), findsOneWidget);
    expect(find.text('黑神话悟空 结果视频 5'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -450));
    await tester.pump();
    expect(find.text('黑神话悟空 结果视频 7'), findsOneWidget);

    // 测试输入框设置关键词与点击搜索按钮提交
    final textField = tester.widget<TextField>(find.byType(TextField));
    textField.controller?.text = 'Flutter大屏';
    await tester.tap(find.text('搜索'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(fakeNotifier.searchCallCount, 2);
    expect(fakeNotifier.lastQuery, 'Flutter大屏');
  });

  testWidgets('search hot words return to input and top bar restores content', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final fakeNotifier = _FakeSearchNotifier(
      const SearchState(hotWords: ['黑神话悟空', '2026新番']),
    );
    final imeGateway = _FakeTvImeGateway();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          searchProvider.overrideWith(() => fakeNotifier),
          authProvider.overrideWith(_StaticAuthNotifier.new),
          tvImeGatewayProvider.overrideWithValue(imeGateway),
        ],
        child: MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: Scaffold(
            body: Column(
              children: [
                const TvTopHeader(currentPath: RoutePaths.search),
                const Expanded(child: TvSearchScreen()),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final textField = tester.widget<TextField>(find.byType(TextField));
    textField.focusNode!.requestFocus();
    await tester.pump();

    await tester.tap(find.text('黑神话悟空'));
    await tester.pump();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'SearchInput');

    TvFocusCoordinator.instance.focusTo(TvFocusId.topSearch);
    await tester.pump();
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'TopSearchAction');

    final beforeDown = FocusManager.instance.primaryFocus;
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus, isNot(same(beforeDown)));
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'SearchInput');

    TvFocusCoordinator.instance.focusTo(TvFocusId.topSearch);
    await tester.pump();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'SearchInput');
  });

  testWidgets('search input opens IME and exits editing with D-Pad or back', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final fakeNotifier = _FakeSearchNotifier(
      const SearchState(hotWords: ['黑神话悟空', '2026新番']),
    );
    final imeGateway = _FakeTvImeGateway();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          searchProvider.overrideWith(() => fakeNotifier),
          authProvider.overrideWith(_StaticAuthNotifier.new),
          tvImeGatewayProvider.overrideWithValue(imeGateway),
        ],
        child: MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: TvBackRoot(
            child: Scaffold(
              body: Column(
                children: [
                  const TvTopHeader(currentPath: RoutePaths.search),
                  const Expanded(child: TvSearchScreen()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(FocusManager.instance.primaryFocus?.debugLabel, 'SearchInput');
    expect(imeGateway.startInlineCount, 0);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(imeGateway.startInlineCount, 1);

    // 隐形原生 EditText 实时同步输入文本
    imeGateway.emitInline(const TvInlineImeTextChanged('塞尔达'));
    await tester.pump();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      '塞尔达',
    );

    // 编辑态按向下键切走焦点到热搜词
    imeGateway.emitInline(const TvInlineImeExited('down'));
    await tester.pump();

    expect(
      TvFocusRuntime.current?.diagnosticsSnapshot.currentTargetKey,
      'search.hot.1.黑神话悟空',
    );

    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'SearchInput');

    await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    // 编辑态按向上键切走焦点到顶栏搜索项
    imeGateway.emitInline(const TvInlineImeExited('up'));
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'TopSearchAction');

    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'SearchInput');

    await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    // 编辑态按向右键切走焦点到清除或搜索按钮
    imeGateway.emitInline(const TvInlineImeExited('right'));
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'SearchClearAction');

    // 重新进入编辑态并提交搜索
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
    await tester.pump();
    imeGateway.emitInline(const TvInlineImeSubmitted('塞尔达'));
    await tester.pump();
    expect(fakeNotifier.searchCallCount, 1);
    expect(fakeNotifier.lastQuery, '塞尔达');
    expect(imeGateway.stopInlineCount, greaterThan(0));
  });

  testWidgets('search input reports an unavailable TV IME', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final fakeNotifier = _FakeSearchNotifier(
      const SearchState(hotWords: ['黑神话悟空']),
    );
    final imeGateway = _FakeTvImeGateway(
      showResult: const TvImeUnavailable(TvImeFailureCode.platformError),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          searchProvider.overrideWith(() => fakeNotifier),
          tvImeGatewayProvider.overrideWithValue(imeGateway),
        ],
        child: MaterialApp(
          builder: TvFocusRoot.wrap(),
          home: const Scaffold(body: TvSearchScreen()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(find.text('电视输入法暂未响应，请检查系统输入法设置后重试'), findsOneWidget);
  });
}
