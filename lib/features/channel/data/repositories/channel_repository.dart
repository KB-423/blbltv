import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/api_client.dart';
import '../../../../models/video/video_item_model.dart';
import '../models/channel_item_model.dart';

/// 频道与细分频道视频数据仓库 (全量真实官方接口，零Mock)
class ChannelRepository {
  final ApiClient _apiClient;

  ChannelRepository(this._apiClient);

  static int _parseInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString()) ?? 0;
  }

  static String _normalizeCoverUrl(dynamic rawPic) {
    final pic = rawPic?.toString() ?? '';
    if (pic.startsWith('//')) return 'https:$pic';
    return pic;
  }

  static int _parseDuration(dynamic duration) {
    if (duration == null) return 0;
    if (duration is int) return duration;
    if (duration is num) return duration.toInt();
    if (duration is String) {
      final parts = duration.split(':');
      if (parts.length == 2) {
        final m = int.tryParse(parts[0]) ?? 0;
        final s = int.tryParse(parts[1]) ?? 0;
        return m * 60 + s;
      } else if (parts.length == 3) {
        final h = int.tryParse(parts[0]) ?? 0;
        final m = int.tryParse(parts[1]) ?? 0;
        final s = int.tryParse(parts[2]) ?? 0;
        return h * 3600 + m * 60 + s;
      }
      return int.tryParse(duration) ?? 0;
    }
    return 0;
  }

  static VideoItemModel _parseItem(Map<String, dynamic> item) {
    final durationSec = _parseDuration(item['duration']);
    final ownerMap = item['owner'] as Map<String, dynamic>? ?? {};
    final statMap = item['stat'] as Map<String, dynamic>? ?? {};

    return VideoItemModel(
      id: _parseInt(item['aid'] ?? item['id']),
      bvid: item['bvid']?.toString() ?? '',
      title: item['title']?.toString() ?? '',
      pic: _normalizeCoverUrl(item['pic']),
      duration: durationSec,
      owner: VideoOwner(
        mid: _parseInt(ownerMap['mid'] ?? item['mid']),
        name: ownerMap['name']?.toString() ?? (item['author']?.toString() ?? ''),
        face: _normalizeCoverUrl(ownerMap['face']),
      ),
      stat: VideoStat(
        view: _parseInt(statMap['view'] ?? item['play']),
        favorite: _parseInt(statMap['favorite'] ?? item['favorites']),
        coin: _parseInt(statMap['coin'] ?? item['coins']),
        reply: _parseInt(
          statMap['reply'] ?? item['review'] ?? item['video_review'],
        ),
      ),
      rcmdReason:
          item['tname']?.toString() ?? item['typename']?.toString(),
    );
  }

  static String _formatYmd(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y$m$d';
  }

  /// 调用 B 站子分区热度分页接口 (`s.search.bilibili.com/cate/search`)
  Future<List<VideoItemModel>> _fetchCateSearch({
    required int rid,
    required int pn,
    required int ps,
  }) async {
    final now = DateTime.now();
    final monthAgo = now.subtract(const Duration(days: 30));
    final res = await _apiClient.get<Map<String, dynamic>>(
      ApiConstants.channelCateSearch,
      queryParameters: {
        'main_ver': 'v3',
        'search_type': 'video',
        'view_type': 'hot_rank',
        'order': 'click',
        'copy_right': -1,
        'cate_id': rid,
        'page': pn,
        'pagesize': ps,
        'time_from': _formatYmd(monthAgo),
        'time_to': _formatYmd(now),
      },
    );

    final body = res.data;
    if (body == null || body['code'] != 0) return const [];

    if (body['result'] is List) {
      return (body['result'] as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(_parseItem)
          .where((v) => v.bvid.isNotEmpty)
          .toList();
    }
    if (body['data'] is List) {
      return (body['data'] as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(_parseItem)
          .where((v) => v.bvid.isNotEmpty)
          .toList();
    }
    if (body['data'] is Map && body['data']['archives'] is List) {
      return (body['data']['archives'] as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(_parseItem)
          .where((v) => v.bvid.isNotEmpty)
          .toList();
    }
    return const [];
  }

  /// 调用主分区最新分页接口 (`/x/web-interface/newlist`)
  Future<List<VideoItemModel>> _fetchNewList({
    required int rid,
    required int pn,
    required int ps,
  }) async {
    final res = await _apiClient.get<Map<String, dynamic>>(
      ApiConstants.channelNewList,
      queryParameters: {
        'rid': rid,
        'pn': pn,
        'ps': ps,
      },
    );

    final body = res.data;
    if (body == null || body['code'] != 0 || body['data'] == null) {
      return const [];
    }

    final data = body['data'];
    if (data is Map && data['archives'] is List) {
      return (data['archives'] as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(_parseItem)
          .where((v) => v.bvid.isNotEmpty)
          .toList();
    }
    if (data is List) {
      return data
          .whereType<Map<String, dynamic>>()
          .map(_parseItem)
          .where((v) => v.bvid.isNotEmpty)
          .toList();
    }
    return const [];
  }

  /// 获取指定分区/细分频道的视频列表 (支持所有主频道与细分频道真分页，稳定 20 条/页)
  Future<List<VideoItemModel>> fetchChannelVideos({
    required int rid,
    int pn = 1,
    int ps = 20,
  }) async {
    try {
      // 1. 细分频道优先走官方 `cate/search` 分页接口 (稳定 20 条/页)
      final cateList = await _fetchCateSearch(rid: rid, pn: pn, ps: ps);
      if (cateList.isNotEmpty) {
        return cateList;
      }

      // 2. 一级主频道走官方 `newlist` 分页接口 (稳定 20 条/页)
      final newList = await _fetchNewList(rid: rid, pn: pn, ps: ps);
      if (newList.isNotEmpty) {
        return newList;
      }

      // 3. 针对无独立 `newlist` 入口的一级合集频道 (如 汽车223/动物圈217/运动234)，聚合其子频道同页数据
      final parentMatch = MainChannel.defaultChannels.where(
        (m) => m.rid == rid,
      );
      if (parentMatch.isNotEmpty) {
        final leafSubs =
            parentMatch.first.subChannels.where((s) => s.rid != rid).toList();
        if (leafSubs.isNotEmpty) {
          final perSubCount = (ps / leafSubs.length).ceil().clamp(4, 10);
          final batches = await Future.wait(
            leafSubs.map(
              (sub) => _fetchCateSearch(
                rid: sub.rid,
                pn: pn,
                ps: perSubCount,
              ).catchError((_) => const <VideoItemModel>[]),
            ),
          );
          final seen = <String>{};
          final merged = <VideoItemModel>[];
          for (final batch in batches) {
            for (final v in batch) {
              if (seen.add(v.bvid)) {
                merged.add(v);
              }
            }
          }
          if (merged.isNotEmpty) {
            return merged.take(ps).toList();
          }
        }
      }

      // 4. 仅当以上分页接口全部无数据时，首屏兜底排行榜接口
      if (pn == 1) {
        final fallbackRes = await _apiClient.get<Map<String, dynamic>>(
          ApiConstants.channelRankingRegion,
          queryParameters: {
            'rid': rid,
            'day': 3,
          },
        );
        final fbData = fallbackRes.data;
        if (fbData != null && fbData['code'] == 0 && fbData['data'] != null) {
          final rawList = fbData['data'] as List<dynamic>? ?? [];
          if (rawList.isNotEmpty) {
            return rawList
                .whereType<Map<String, dynamic>>()
                .map(_parseItem)
                .where((v) => v.bvid.isNotEmpty)
                .toList();
          }
        }
      }

      return const [];
    } catch (e) {
      debugPrint('[ChannelRepository] 获取细分频道(rid: $rid, pn: $pn)视频失败: $e');
      rethrow;
    }
  }
}

final channelRepositoryProvider = Provider<ChannelRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return ChannelRepository(client);
});
