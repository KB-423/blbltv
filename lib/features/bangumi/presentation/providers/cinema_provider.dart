import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/bangumi_season_model.dart';
import '../../data/repositories/bangumi_repository.dart';

/// 影视频道顶部分区
enum CinemaTab {
  all('全部影视', null),
  movie('电影', 2),
  tvSeries('电视剧', 5),
  documentary('纪录片', 3),
  variety('综艺', 7);

  final String label;
  final int? seasonType;
  const CinemaTab(this.label, this.seasonType);
}

/// 影视横向分类货架楼层（Swimlane）
class CinemaShelf {
  final String id;
  final String title;
  final List<BangumiSeasonModel> items;

  const CinemaShelf({
    required this.id,
    required this.title,
    required this.items,
  });
}

class CinemaState {
  final CinemaTab activeTab;
  final List<CinemaShelf> shelves;
  final bool isLoading;
  final String? error;

  const CinemaState({
    this.activeTab = CinemaTab.all,
    this.shelves = const [],
    this.isLoading = false,
    this.error,
  });

  CinemaState copyWith({
    CinemaTab? activeTab,
    List<CinemaShelf>? shelves,
    bool? isLoading,
    String? error,
  }) {
    return CinemaState(
      activeTab: activeTab ?? this.activeTab,
      shelves: shelves ?? this.shelves,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

class CinemaNotifier extends Notifier<CinemaState> {
  final Map<CinemaTab, List<CinemaShelf>> _tabCache = {};
  int _requestId = 0;

  @override
  CinemaState build() {
    Future.microtask(() => loadTab(CinemaTab.all));
    return const CinemaState(isLoading: true);
  }

  BangumiRepository get _repository => ref.read(bangumiRepositoryProvider);

  Future<void> selectTab(CinemaTab tab) async {
    if (state.activeTab == tab && state.shelves.isNotEmpty && !state.isLoading) {
      return;
    }
    await loadTab(tab);
  }

  Future<void> refresh() => loadTab(state.activeTab, forceRefresh: true);

  Future<void> loadTab(CinemaTab tab, {bool forceRefresh = false}) async {
    final reqId = ++_requestId;
    if (!forceRefresh && _tabCache.containsKey(tab)) {
      state = CinemaState(
        activeTab: tab,
        shelves: _tabCache[tab]!,
        isLoading: false,
      );
      return;
    }

    state = state.copyWith(
      activeTab: tab,
      isLoading: true,
      error: null,
    );

    try {
      final shelves = tab == CinemaTab.all
          ? await _fetchAllOverviewShelves()
          : await _fetchTypedCategoryShelves(tab);

      if (reqId != _requestId) return;
      if (shelves.isEmpty) {
        state = state.copyWith(
          activeTab: tab,
          shelves: const [],
          isLoading: false,
          error: '暂无可展示的影视片单',
        );
        return;
      }

      _tabCache[tab] = shelves;
      state = CinemaState(
        activeTab: tab,
        shelves: shelves,
        isLoading: false,
      );
    } catch (e) {
      if (reqId != _requestId) return;
      debugPrint('[CinemaNotifier] 加载 ${tab.label} 失败: $e');
      state = state.copyWith(
        activeTab: tab,
        isLoading: false,
        error: '加载${tab.label}失败: $e',
      );
    }
  }

  Future<List<CinemaShelf>> _fetchAllOverviewShelves() async {
    final specs = <({String id, String title, int seasonType, int order})>[
      (id: 'hot_movie', title: '当前热播 · 电影', seasonType: 2, order: 2),
      (id: 'hot_tv', title: '当前热播 · 电视剧', seasonType: 5, order: 2),
      (id: 'top_movie', title: '高分推荐 · 电影', seasonType: 2, order: 4),
      (id: 'top_tv', title: '高分推荐 · 电视剧', seasonType: 5, order: 4),
      (id: 'hot_doc', title: '热门纪录片', seasonType: 3, order: 2),
      (id: 'hot_variety', title: '热门综艺', seasonType: 7, order: 2),
    ];

    final results = await Future.wait(
      specs.map((spec) async {
        try {
          final items = await _repository.fetchSeasonIndex(
            seasonType: spec.seasonType,
            order: spec.order,
            page: 1,
            pageSize: 12,
          );
          if (items.isEmpty) return null;
          return CinemaShelf(id: spec.id, title: spec.title, items: items);
        } catch (e) {
          debugPrint('[CinemaNotifier] 楼层 ${spec.title} 失败: $e');
          return null;
        }
      }),
    );

    return results.whereType<CinemaShelf>().toList();
  }

  Future<List<CinemaShelf>> _fetchTypedCategoryShelves(CinemaTab tab) async {
    final seasonType = tab.seasonType!;
    final styleFuture = _repository.fetchStyleFilters(seasonType: seasonType);
    final hotFuture = _repository.fetchSeasonIndex(
      seasonType: seasonType,
      order: 2,
      page: 1,
      pageSize: 12,
    );
    final topFuture = _repository.fetchSeasonIndex(
      seasonType: seasonType,
      order: 4,
      page: 1,
      pageSize: 12,
    );

    final styles = await styleFuture;
    final hotItems = await hotFuture;
    final topItems = await topFuture;

    final shelves = <CinemaShelf>[];
    if (hotItems.isNotEmpty) {
      shelves.add(
        CinemaShelf(
          id: '${tab.name}_hot',
          title: '当前热播 · ${tab.label}',
          items: hotItems,
        ),
      );
    }
    if (topItems.isNotEmpty) {
      shelves.add(
        CinemaShelf(
          id: '${tab.name}_top',
          title: '高分口碑 · ${tab.label}',
          items: topItems,
        ),
      );
    }

    final topStyles = styles.take(5).toList();
    if (topStyles.isNotEmpty) {
      final styleResults = await Future.wait(
        topStyles.map((style) async {
          try {
            final items = await _repository.fetchSeasonIndex(
              seasonType: seasonType,
              order: 2,
              styleId: style.id,
              page: 1,
              pageSize: 12,
            );
            if (items.isEmpty) return null;
            return CinemaShelf(
              id: '${tab.name}_style_${style.id}',
              title: style.name,
              items: items,
            );
          } catch (e) {
            debugPrint('[CinemaNotifier] 题材 ${style.name} 加载失败: $e');
            return null;
          }
        }),
      );
      shelves.addAll(styleResults.whereType<CinemaShelf>());
    }

    return shelves;
  }
}

final cinemaProvider = NotifierProvider<CinemaNotifier, CinemaState>(
  CinemaNotifier.new,
);
