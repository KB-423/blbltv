import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/api_client.dart';
import '../models/bangumi_episode_model.dart';
import '../models/bangumi_pay_info.dart';
import '../models/bangumi_season_model.dart';

/// 追番与影视数据仓库 (全量真实官方接口，零Mock)
class BangumiRepository {
  final ApiClient _apiClient;

  BangumiRepository(this._apiClient);

  /// 分页获取番剧/影视季度索引列表（支持任意 seasonType、排序 order 与题材 styleId）
  Future<List<BangumiSeasonModel>> fetchSeasonIndex({
    required int seasonType,
    int order = 2,
    int styleId = -1,
    int page = 1,
    int pageSize = 16,
  }) async {
    try {
      final res = await _apiClient.get<Map<String, dynamic>>(
        ApiConstants.bangumiSeasonIndex,
        queryParameters: {
          'season_type': seasonType,
          'pagesize': pageSize,
          'page': page,
          'order': order,
          'style_id': styleId,
          'st': seasonType,
          'type': 1,
        },
      );

      final data = res.data;
      if (data != null && data['code'] == 0 && data['data'] != null) {
        final list = data['data']['list'] as List<dynamic>? ?? [];
        return list
            .whereType<Map>()
            .map(
              (item) => BangumiSeasonModel.fromJson(
                Map<String, dynamic>.from(item),
              ),
            )
            .toList();
      }

      throw Exception(
        data?['message'] ?? '获取影视索引失败 (code: ${data?['code']})',
      );
    } catch (e) {
      debugPrint('[BangumiRepository] 获取影视索引失败(type=$seasonType): $e');
      rethrow;
    }
  }

  /// 动态获取官方真实题材分类（style_id）列表，零硬编码
  Future<List<({int id, String name})>> fetchStyleFilters({
    required int seasonType,
  }) async {
    try {
      final res = await _apiClient.get<Map<String, dynamic>>(
        ApiConstants.bangumiSeasonCondition,
        queryParameters: {
          'season_type': seasonType,
          'type': 1,
        },
      );
      final data = res.data;
      if (data != null && data['code'] == 0 && data['data'] != null) {
        final filters = data['data']['filter'] as List<dynamic>? ?? const [];
        for (final filter in filters) {
          if (filter is! Map) continue;
          if (filter['field']?.toString() == 'style_id') {
            final values = filter['values'] as List<dynamic>? ?? const [];
            return values
                .whereType<Map>()
                .map((v) {
                  final rawId = int.tryParse(v['keyword']?.toString() ?? '') ?? -1;
                  final name = v['name']?.toString() ?? '';
                  return (id: rawId, name: name);
                })
                .where((entry) => entry.id > 0 && entry.name.isNotEmpty)
                .toList();
          }
        }
      }
      return const [];
    } catch (e) {
      debugPrint('[BangumiRepository] 获取题材分类失败(type=$seasonType): $e');
      return const [];
    }
  }

  /// 分页获取番剧季度索引列表
  Future<List<BangumiSeasonModel>> fetchSeasonList({
    int page = 1,
    int pageSize = 20,
  }) => fetchSeasonIndex(
    seasonType: 1,
    order: 3,
    page: page,
    pageSize: pageSize,
  );

  /// 获取番剧季度明细 (解析剧集列表与第一集 bvid，用于一键起播)
  Future<Map<String, dynamic>> fetchSeasonDetail(int seasonId) async {
    try {
      final res = await _apiClient.get<Map<String, dynamic>>(
        ApiConstants.bangumiSeasonInfo,
        queryParameters: {
          'season_id': seasonId,
        },
      );

      final data = res.data;
      if (data != null && data['code'] == 0 && data['result'] != null) {
        return Map<String, dynamic>.from(data['result'] as Map);
      }

      throw Exception(
        data?['message'] ?? '获取番剧详情失败 (code: ${data?['code']})',
      );
    } catch (e) {
      debugPrint('[BangumiRepository] 获取番剧详情失败: $e');
      rethrow;
    }
  }

  /// 获取番剧剧集列表与季度标题（兼容旧调用方）
  Future<(String, List<BangumiEpisodeModel>)> fetchSeasonEpisodes(
      int seasonId) async {
    final content = await fetchSeasonPlayableContent(seasonId);
    return (content.seasonTitle, content.episodes);
  }

  /// 获取番剧可播放内容：优先正片 `episodes`；若正片尚未上线（如仅预告片/PV 的剧场版），
  /// 自动回退解析 `section` 中含有效 `bvid` / `cid` 的预告片并标记 `isTrailerOnly`。
  Future<
    ({
      String seasonTitle,
      List<BangumiEpisodeModel> episodes,
      bool isTrailerOnly,
      String pubTimeShow,
      BangumiPayInfo? payInfo,
    })
  >
  fetchSeasonPlayableContent(int seasonId) async {
    final detail = await fetchSeasonDetail(seasonId);
    final seasonTitle = detail['season_title'] as String? ??
        detail['title'] as String? ??
        '番剧播放';
    final publish = detail['publish'];
    final pubTimeShow = publish is Map
        ? (publish['pub_time_show']?.toString().trim() ?? '')
        : '';
    final payInfo = BangumiPayInfo.fromSeasonDetail(detail, seasonId: seasonId);

    final rawList = detail['episodes'] as List<dynamic>? ?? const [];
    final mainEpisodes = rawList
        .whereType<Map>()
        .map((e) => BangumiEpisodeModel.fromJson(Map<String, dynamic>.from(e)))
        .where((ep) => ep.bvid.isNotEmpty && ep.cid > 0)
        .toList();

    if (mainEpisodes.isNotEmpty) {
      return (
        seasonTitle: seasonTitle,
        episodes: mainEpisodes,
        isTrailerOnly: false,
        pubTimeShow: pubTimeShow,
        payInfo: payInfo,
      );
    }

    // 正片列表为空时，回退解析 section 中的预告片 / PV（过滤无 bvid/cid 的活动跳转项）
    final rawSections = detail['section'] as List<dynamic>? ?? const [];
    final trailerEpisodes = <BangumiEpisodeModel>[];
    for (final sec in rawSections) {
      if (sec is! Map) continue;
      final secTitle = sec['title']?.toString().trim() ?? '';
      final secEpisodes = sec['episodes'] as List<dynamic>? ?? const [];
      for (final rawEp in secEpisodes) {
        if (rawEp is! Map) continue;
        final parsed = BangumiEpisodeModel.fromJson(
          Map<String, dynamic>.from(rawEp),
        );
        if (parsed.bvid.isEmpty || parsed.cid <= 0) continue;
        trailerEpisodes.add(
          parsed.copyWith(
            badge: parsed.badge.isNotEmpty
                ? parsed.badge
                : (secTitle.isNotEmpty ? secTitle : '预告'),
          ),
        );
      }
    }

    return (
      seasonTitle: seasonTitle,
      episodes: trailerEpisodes,
      isTrailerOnly: trailerEpisodes.isNotEmpty,
      pubTimeShow: pubTimeShow,
      payInfo: payInfo,
    );
  }

  /// 查询当前登录账号对指定 PGC 剧集的实时购买状态、折后价与官方弹窗文案。
  Future<BangumiPayInfo?> fetchSeasonUserStatus(int seasonId) async {
    try {
      final res = await _apiClient.get<Map<String, dynamic>>(
        ApiConstants.bangumiSeasonUserStatus,
        queryParameters: {'season_id': seasonId},
      );
      final data = res.data;
      if (data != null && data['code'] == 0 && data['result'] is Map) {
        return BangumiPayInfo.fromUserStatus(
          Map<String, dynamic>.from(data['result'] as Map),
          seasonId: seasonId,
        );
      }
      return null;
    } catch (e) {
      debugPrint('[BangumiRepository] 查询剧集购买状态失败(seasonId=$seasonId): $e');
      return null;
    }
  }
}

final bangumiRepositoryProvider = Provider<BangumiRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return BangumiRepository(client);
});
