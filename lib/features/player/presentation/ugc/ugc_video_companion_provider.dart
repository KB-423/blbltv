import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../models/video/video_collection_model.dart';
import '../../../../models/video/video_item_model.dart';
import '../../../../models/video/video_part_model.dart';
import '../../data/repositories/player_repository.dart';

/// 普通投稿视频（UGC）按 `bvid` 自驱动的伴随业务数据与互动状态。
///
/// 无论稿件来自推荐、热门、搜索、历史、收藏、频道、动态还是相关推荐连播，
/// 只要通过 [TvUgcPlayer] 播放，即自动共享同一套：
/// - 真实作者、简介、合集（`ugcSeason`）与分P（`parts`）
/// - 底部卡片组（「相关推荐」+「UP主更多作品」）
/// - 互动状态与操作（点赞、点踩、投币、收藏、一键三连）
@immutable
class UgcVideoCompanionState {
  final String bvid;
  final int aid;
  final String title;
  final String author;
  final int authorMid;
  final String description;
  final VideoCollectionModel? ugcSeason;
  final List<VideoPartItem> parts;
  final List<VideoItemModel> relatedVideos;
  final List<VideoItemModel> upWorks;
  final bool hasLike;
  final bool hasDislike;
  final bool hasCoin;
  final bool hasFav;
  final bool hasInteractionOverride;

  const UgcVideoCompanionState({
    this.bvid = '',
    this.aid = 0,
    this.title = '',
    this.author = '',
    this.authorMid = 0,
    this.description = '',
    this.ugcSeason,
    this.parts = const [],
    this.relatedVideos = const [],
    this.upWorks = const [],
    this.hasLike = false,
    this.hasDislike = false,
    this.hasCoin = false,
    this.hasFav = false,
    this.hasInteractionOverride = false,
  });

  UgcVideoCompanionState copyWith({
    int? aid,
    String? title,
    String? author,
    int? authorMid,
    String? description,
    VideoCollectionModel? ugcSeason,
    List<VideoPartItem>? parts,
    List<VideoItemModel>? relatedVideos,
    List<VideoItemModel>? upWorks,
    bool? hasLike,
    bool? hasDislike,
    bool? hasCoin,
    bool? hasFav,
    bool? hasInteractionOverride,
  }) {
    return UgcVideoCompanionState(
      bvid: bvid,
      aid: aid ?? this.aid,
      title: title ?? this.title,
      author: author ?? this.author,
      authorMid: authorMid ?? this.authorMid,
      description: description ?? this.description,
      ugcSeason: ugcSeason ?? this.ugcSeason,
      parts: parts ?? this.parts,
      relatedVideos: relatedVideos ?? this.relatedVideos,
      upWorks: upWorks ?? this.upWorks,
      hasLike: hasLike ?? this.hasLike,
      hasDislike: hasDislike ?? this.hasDislike,
      hasCoin: hasCoin ?? this.hasCoin,
      hasFav: hasFav ?? this.hasFav,
      hasInteractionOverride:
          hasInteractionOverride ?? this.hasInteractionOverride,
    );
  }
}

class UgcVideoCompanionNotifier extends Notifier<UgcVideoCompanionState> {
  final String bvid;
  bool _disposed = false;

  UgcVideoCompanionNotifier(this.bvid);

  PlayerRepository get _repository => ref.read(playerRepositoryProvider);

  @override
  UgcVideoCompanionState build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
    });
    if (bvid.isNotEmpty) {
      Future.microtask(_loadAll);
    }
    return UgcVideoCompanionState(bvid: bvid);
  }

  Future<void> _loadAll() async {
    if (_disposed || bvid.isEmpty) return;
    try {
      // 提前触发依赖解析；若运行在无 StorageService 的纯 UI 单测环境下，静默退出
      _repository;
    } catch (e) {
      debugPrint('[UgcCompanion] 跳过伴随加载（无 Repository 依赖）: $e');
      return;
    }

    // 并行拉取完整稿件详情、相关推荐与互动态；单路失败不阻塞其它数据
    final detailFuture = _loadDetailAndUpWorks();
    final relatedFuture = _loadRelated();
    final likeFuture = _loadHasLike();
    final coinFuture = _loadHasCoin();

    await Future.wait<void>([
      detailFuture,
      relatedFuture,
      likeFuture,
      coinFuture,
    ]);
  }

  Future<void> _loadDetailAndUpWorks() async {
    try {
      final detail = await _repository.fetchFullVideoDetail(bvid);
      if (_disposed) return;
      final mid = detail.owner?.mid ?? 0;
      state = state.copyWith(
        aid: detail.aid,
        title: detail.title,
        author: detail.owner?.name ?? '',
        authorMid: mid,
        description: detail.desc,
        ugcSeason: detail.ugcSeason,
        parts: detail.pages,
      );
      final favFuture = detail.aid > 0 ? _loadHasFav(detail.aid) : Future<void>.value();
      final worksFuture = mid > 0
          ? _loadUpWorks(mid)
          : Future<void>.value();
      await Future.wait<void>([favFuture, worksFuture]);
    } catch (e) {
      debugPrint('[UgcCompanion] 拉取稿件详情/UP作品异常 ($bvid): $e');
    }
  }

  Future<void> _loadUpWorks(int mid) async {
    try {
      final works = (await _repository.fetchUpWorks(mid: mid))
          .where((v) => v.bvid != bvid)
          .toList(growable: false);
      if (_disposed) return;
      if (works.isNotEmpty) {
        state = state.copyWith(upWorks: works);
      }
    } catch (e) {
      debugPrint('[UgcCompanion] 拉取UP作品异常 ($bvid): $e');
    }
  }

  Future<void> _loadRelated() async {
    try {
      final related = await _repository.fetchRelatedVideos(bvid);
      if (_disposed) return;
      if (related.isNotEmpty) {
        state = state.copyWith(relatedVideos: related);
      }
    } catch (e) {
      debugPrint('[UgcCompanion] 拉取相关推荐异常 ($bvid): $e');
    }
  }

  Future<void> _loadHasLike() async {
    try {
      final liked = await _repository.fetchHasLike(bvid);
      if (_disposed || state.hasInteractionOverride) return;
      state = state.copyWith(hasLike: liked);
    } catch (e) {
      debugPrint('[UgcCompanion] 查询点赞状态异常 ($bvid): $e');
    }
  }

  Future<void> _loadHasCoin() async {
    try {
      final coined = await _repository.fetchHasCoin(bvid);
      if (_disposed || state.hasInteractionOverride) return;
      state = state.copyWith(hasCoin: coined);
    } catch (e) {
      debugPrint('[UgcCompanion] 查询投币状态异常 ($bvid): $e');
    }
  }

  Future<void> _loadHasFav(int aid) async {
    try {
      final favoured = await _repository.fetchHasFav(aid);
      if (_disposed || state.hasInteractionOverride) return;
      state = state.copyWith(hasFav: favoured);
    } catch (e) {
      debugPrint('[UgcCompanion] 查询收藏状态异常 ($bvid): $e');
    }
  }

  Future<void> toggleLike() async {
    if (_disposed || bvid.isEmpty) return;
    final prevLiked = state.hasLike;
    final prevDislike = state.hasDislike;
    final next = !prevLiked;
    state = state.copyWith(
      hasLike: next,
      hasDislike: next ? false : prevDislike,
      hasInteractionOverride: true,
    );
    final ok = await _repository.toggleLike(
      bvid: bvid,
      currentLiked: prevLiked,
    );
    if (!ok && !_disposed) {
      state = state.copyWith(hasLike: prevLiked, hasDislike: prevDislike);
    }
  }

  void toggleDislike() {
    if (_disposed || bvid.isEmpty) return;
    final next = !state.hasDislike;
    state = state.copyWith(
      hasDislike: next,
      hasLike: next ? false : state.hasLike,
      hasInteractionOverride: true,
    );
  }

  Future<void> addCoin() async {
    if (_disposed || bvid.isEmpty || state.hasCoin) return;
    state = state.copyWith(hasCoin: true, hasInteractionOverride: true);
    final ok = await _repository.addCoin(bvid: bvid, multiply: 1);
    if (!ok && !_disposed) {
      state = state.copyWith(hasCoin: false);
    }
  }

  Future<void> toggleFavorite() async {
    if (_disposed || bvid.isEmpty || state.aid <= 0) return;
    final prevFav = state.hasFav;
    state = state.copyWith(
      hasFav: !prevFav,
      hasInteractionOverride: true,
    );
    final ok = await _repository.toggleFavorite(
      aid: state.aid,
      currentFav: prevFav,
    );
    if (!ok && !_disposed) {
      state = state.copyWith(hasFav: prevFav);
    }
  }

  Future<void> doTriple() async {
    if (_disposed || bvid.isEmpty) return;
    final prevLike = state.hasLike;
    final prevDislike = state.hasDislike;
    final prevCoin = state.hasCoin;
    final prevFav = state.hasFav;
    state = state.copyWith(
      hasLike: true,
      hasDislike: false,
      hasCoin: true,
      hasFav: true,
      hasInteractionOverride: true,
    );
    final ok = await _repository.doTriple(bvid);
    if (!ok && !_disposed) {
      state = state.copyWith(
        hasLike: prevLike,
        hasDislike: prevDislike,
        hasCoin: prevCoin,
        hasFav: prevFav,
      );
    }
  }
}

final ugcVideoCompanionProvider = NotifierProvider.autoDispose
    .family<UgcVideoCompanionNotifier, UgcVideoCompanionState, String>(
      UgcVideoCompanionNotifier.new,
    );
