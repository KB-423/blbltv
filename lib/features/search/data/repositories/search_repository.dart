import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/api_client.dart';
import '../../../../models/video/video_item_model.dart';
import '../../../bangumi/data/models/bangumi_season_model.dart';

/// 搜索功能数据仓库
class SearchRepository {
  final ApiClient _apiClient;

  SearchRepository(this._apiClient);

  /// 安全解析可能是 String 或 Map 的接口响应数据
  Map<String, dynamic>? _parseResponseMap(dynamic rawData) {
    if (rawData == null) return null;
    if (rawData is Map<String, dynamic>) {
      return rawData;
    }
    if (rawData is Map) {
      return rawData.cast<String, dynamic>();
    }
    if (rawData is String) {
      try {
        final decoded = jsonDecode(rawData);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        } else if (decoded is Map) {
          return decoded.cast<String, dynamic>();
        }
      } on FormatException catch (e) {
        debugPrint('[SearchRepository] 非 JSON 响应体: $e');
      }
    }
    return null;
  }

  /// 获取实时热搜关键词列表
  Future<List<String>> fetchHotSearchWords() async {
    try {
      final res = await _apiClient.get(
        ApiConstants.hotSearchList,
      );

      final data = _parseResponseMap(res.data);
      if (data != null && data['code'] == 0 && data['list'] != null) {
        final List<dynamic> list = data['list'];
        return list
            .map((item) {
              if (item is Map) {
                return (item['show_name'] ?? item['keyword'])?.toString() ?? '';
              }
              return '';
            })
            .where((w) => w.isNotEmpty)
            .take(12)
            .toList();
      }
      return [];
    } catch (e) {
      debugPrint('[SearchRepository] 获取热搜词失败: $e');
      return [];
    }
  }

  /// 搜索视频
  /// [page] 分页页码，从 1 开始
  /// [order] 排序方式：totalrank (综合排序), click (最多点击), pubdate (最新发布), dm (最多弹幕)
  Future<({List<VideoItemModel> videos, int numPages, int numResults})>
      searchVideos({
    required String keyword,
    int page = 1,
    String order = 'totalrank',
  }) async {
    try {
      final res = await _apiClient.getWbi(
        ApiConstants.searchByType,
        queryParameters: {
          'search_type': 'video',
          'keyword': keyword,
          'page': page,
          'order': order,
        },
      );

      final data = _parseResponseMap(res.data);
      if (data != null && data['code'] == 0 && data['data'] != null) {
        final searchData = data['data'] as Map<String, dynamic>;
        final int numPages = searchData['numPages'] as int? ?? 0;
        final int numResults = searchData['numResults'] as int? ?? 0;

        final List<dynamic> resultList = searchData['result'] ?? [];
        final List<VideoItemModel> videos = [];

        for (final item in resultList) {
          if (item is Map<String, dynamic>) {
            final bvid = item['bvid']?.toString() ?? '';
            if (bvid.isNotEmpty) {
              videos.add(VideoItemModel.fromSearchJson(item));
            }
          }
        }

        // 4 列大屏网格对齐：如果是中间分页，确保是 4 的整数倍
        final int alignedCount = (videos.length ~/ 4) * 4;
        final finalVideos = (alignedCount > 0 && page < numPages)
            ? videos.take(alignedCount).toList()
            : videos;

        return (
          videos: finalVideos,
          numPages: numPages,
          numResults: numResults,
        );
      }

      throw Exception(
        data?['message'] ?? '搜索失败: 接口返回异常状态 (code: ${data?['code']})',
      );
    } catch (e) {
      debugPrint('[SearchRepository] 搜索视频失败: $e');
      rethrow;
    }
  }

  /// 搜索影视（电影/电视剧/纪录片/综艺 media_ft）与番剧（media_bangumi）
  Future<List<BangumiSeasonModel>> searchPgcMedia({
    required String keyword,
    int page = 1,
  }) async {
    Future<List<BangumiSeasonModel>> fetchType(String searchType) async {
      try {
        final res = await _apiClient.getWbi(
          ApiConstants.searchByType,
          queryParameters: {
            'search_type': searchType,
            'keyword': keyword,
            'page': page,
          },
        );
        final data = _parseResponseMap(res.data);
        if (data == null || data['code'] != 0 || data['data'] == null) {
          return const [];
        }
        final searchData = data['data'] as Map<String, dynamic>;
        final rawList = searchData['result'] as List<dynamic>? ?? const [];
        final results = <BangumiSeasonModel>[];
        for (final item in rawList) {
          if (item is! Map) continue;
          final map = Map<String, dynamic>.from(item);
          final seasonId = (map['season_id'] as num?)?.toInt() ?? 0;
          if (seasonId <= 0) continue;
          final rawTitle = (map['title']?.toString() ?? '')
              .replaceAll(RegExp(r'<[^>]*>'), '')
              .trim();
          var cover = map['cover']?.toString() ?? '';
          if (cover.startsWith('//')) cover = 'https:$cover';
          final scoreObj = map['media_score'];
          final score = scoreObj is Map && scoreObj['score'] != null
              ? '${scoreObj['score']}分'
              : '';
          final badge = (map['season_type_name']?.toString() ?? '').isNotEmpty
              ? map['season_type_name'].toString()
              : (searchType == 'media_ft' ? '影视' : '番剧');
          results.add(
            BangumiSeasonModel(
              seasonId: seasonId,
              title: rawTitle,
              cover: cover,
              badge: badge,
              score: score,
              indexShow: map['index_show']?.toString() ??
                  map['styles']?.toString() ??
                  '',
              desc: map['desc']?.toString() ?? '',
            ),
          );
        }
        return results;
      } catch (e) {
        debugPrint('[SearchRepository] 搜索 $searchType 失败: $e');
        return const [];
      }
    }

    final batches = await Future.wait([
      fetchType('media_ft'),
      fetchType('media_bangumi'),
    ]);
    final seen = <int>{};
    final merged = <BangumiSeasonModel>[];
    for (final list in batches) {
      for (final season in list) {
        if (seen.add(season.seasonId)) {
          merged.add(season);
        }
      }
    }
    return merged;
  }
}

/// Riverpod Provider
final searchRepositoryProvider = Provider<SearchRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return SearchRepository(client);
});
