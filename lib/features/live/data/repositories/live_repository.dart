import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/api_client.dart';
import '../models/live_room_item_model.dart';

/// 直播可选清晰度项
class LiveQualityOption {
  final int qn;
  final String label;

  const LiveQualityOption({required this.qn, required this.label});
}

/// 直播播放流与清晰度集合
class LivePlayInfo {
  final List<String> urls;
  final int currentQn;
  final List<LiveQualityOption> qualities;

  const LivePlayInfo({
    required this.urls,
    required this.currentQn,
    required this.qualities,
  });
}

/// 直播大厅数据仓库 (真实 B 站官方接口，零 Mock)
class LiveRepository {
  final ApiClient _apiClient;

  LiveRepository(this._apiClient);

  /// 获取直播大厅推荐直播间列表 (聚合推荐房间与各大分区热门房间，去重呈现)
  Future<List<LiveRoomItemModel>> fetchLiveRooms({
    int page = 1,
  }) async {
    try {
      dynamic res;
      try {
        res = await _apiClient.getWbi<Map<String, dynamic>>(
          ApiConstants.liveList,
          queryParameters: {
            'platform': 'web',
            'web_location': '444.7',
          },
        );
      } catch (wbiErr) {
        debugPrint('[LiveRepository] Wbi 获取直播列表超时/异常，平滑降级标准直连: $wbiErr');
        res = await _apiClient.get<Map<String, dynamic>>(
          ApiConstants.liveList,
          queryParameters: {
            'platform': 'web',
            'web_location': '444.7',
          },
        );
      }

      final data = res.data;
      if (data != null && data['code'] == 0 && data['data'] != null) {
        final d = data['data'];
        final List<dynamic> rawList = [];

        // 1. 提取推荐直播间流
        final dynamic recommend = d['recommend_room_list'];
        if (recommend is List) {
          rawList.addAll(recommend);
        }

        // 2. 提取各大分区（网游、手游、单机、娱乐等）的直播间列表
        final dynamic modules = d['room_list'];
        if (modules is List) {
          for (final dynamic module in modules) {
            if (module is Map && module['list'] is List) {
              rawList.addAll(module['list'] as List);
            }
          }
        }

        final List<LiveRoomItemModel> results = [];
        final Set<int> seenRoomIds = {};

        for (final dynamic item in rawList) {
          if (item is Map) {
            final map = Map<String, dynamic>.from(item);
            final rawRoomId = map['roomid'] ?? map['room_id'];
            final int rId = rawRoomId is int
                ? rawRoomId
                : (int.tryParse(rawRoomId?.toString() ?? '') ?? 0);

            if (rId > 0 && seenRoomIds.add(rId)) {
              map['roomid'] = rId;
              results.add(LiveRoomItemModel.fromJson(map));
            }
          }
        }

        return results;
      }

      throw Exception(
        data?['message'] ?? '获取直播列表失败 (code: ${data?['code']})',
      );
    } catch (e) {
      debugPrint('[LiveRepository] 获取直播列表异常: $e');
      rethrow;
    }
  }

  /// 获取直播间全部候选播放流（按兼容与稳定优先级排序：HLS-TS-AVC > HLS-fMP4-AVC > FLV-AVC > 其它 HLS > 其它 FLV，涵盖全部备用 CDN host）
  /// 获取直播间播放流列表（包含清晰度列表与当前生效 qn）
  Future<LivePlayInfo> fetchLivePlayInfo(int roomId, {int? qn}) async {
    try {
      final res = await _apiClient.get<Map<String, dynamic>>(
        ApiConstants.livePlayInfo,
        queryParameters: {
          'room_id': roomId,
          'protocol': '0,1',
          'format': '0,1,2',
          'codec': '0,1',
          'qn': qn ?? 10000,
          'platform': 'web',
          'ptype': 8,
          'dolby': 5,
          'panorama': 1,
        },
      );

      final data = res.data;
      if (data != null && data['code'] == 0 && data['data'] != null) {
        final playurlInfo = data['data']['playurl_info'];
        if (playurlInfo != null && playurlInfo['playurl'] != null) {
          final playurl = playurlInfo['playurl'] as Map<String, dynamic>;
          final streamList = playurl['stream'] as List<dynamic>? ?? [];
          final qnDescRaw = playurl['g_qn_desc'] as List<dynamic>? ?? [];
          final descByQn = <int, String>{};
          for (final item in qnDescRaw) {
            if (item is Map) {
              final q = (item['qn'] as num?)?.toInt();
              final desc = item['desc']?.toString() ?? '';
              if (q != null && desc.isNotEmpty) {
                descByQn[q] = desc;
              }
            }
          }

          int resolvedQn = qn ?? 10000;
          final acceptQnSet = <int>{};
          final hlsTsAvc = <String>[];
          final hlsFmp4Avc = <String>[];
          final flvAvc = <String>[];
          final hlsOther = <String>[];
          final flvOther = <String>[];

          for (final stream in streamList) {
            if (stream is! Map) continue;
            final protocol = stream['protocol_name']?.toString() ?? '';
            final formatList = stream['format'] as List<dynamic>? ?? [];

            for (final format in formatList) {
              if (format is! Map) continue;
              final formatName = format['format_name']?.toString() ?? '';
              final codecList = format['codec'] as List<dynamic>? ?? [];

              for (final codec in codecList) {
                if (codec is! Map) continue;
                final curQn = (codec['current_qn'] as num?)?.toInt();
                if (curQn != null && curQn > 0) {
                  resolvedQn = curQn;
                }
                final acceptQn = codec['accept_qn'] as List<dynamic>? ?? [];
                for (final aq in acceptQn) {
                  final v = (aq as num?)?.toInt();
                  if (v != null && v > 0) acceptQnSet.add(v);
                }
                final codecName =
                    codec['codec_name']?.toString().toLowerCase() ?? '';
                final baseUrl = codec['base_url']?.toString() ?? '';
                final urlInfoList = codec['url_info'] as List<dynamic>? ?? [];
                final isAvc = codecName == 'avc' || codecName == 'h264';

                for (final rawInfo in urlInfoList) {
                  if (rawInfo is! Map) continue;
                  final host = rawInfo['host']?.toString() ?? '';
                  final extra = rawInfo['extra']?.toString() ?? '';
                  final fullUrl = '$host$baseUrl$extra';
                  if (host.isEmpty || baseUrl.isEmpty) continue;

                  if (protocol == 'http_hls') {
                    if (formatName == 'ts' && isAvc) {
                      hlsTsAvc.add(fullUrl);
                    } else if (formatName == 'fmp4' && isAvc) {
                      hlsFmp4Avc.add(fullUrl);
                    } else {
                      hlsOther.add(fullUrl);
                    }
                  } else if (formatName == 'flv') {
                    if (isAvc) {
                      flvAvc.add(fullUrl);
                    } else {
                      flvOther.add(fullUrl);
                    }
                  } else {
                    flvOther.add(fullUrl);
                  }
                }
              }
            }
          }

          final ordered = <String>[];
          final seen = <String>{};
          // 优先 FLV-AVC（Media3 FlvExtractor 原生硬解，起播 <1s），
          // 随后按 HLS-TS-AVC > HLS-fMP4-AVC > 其它 HLS（含 HEVC）> 其它 FLV 自动容灾切换
          for (final bucket in [
            flvAvc,
            hlsTsAvc,
            hlsFmp4Avc,
            hlsOther,
            flvOther,
          ]) {
            for (final url in bucket) {
              if (seen.add(url)) ordered.add(url);
            }
          }

          final sortedQns = (acceptQnSet.isNotEmpty
                  ? acceptQnSet.toList()
                  : descByQn.keys.toList())
            ..sort((a, b) => b.compareTo(a));
          final qualities = [
            for (final q in sortedQns)
              LiveQualityOption(
                qn: q,
                label: descByQn[q] ?? _fallbackLiveQnLabel(q),
              ),
          ];

          if (ordered.isNotEmpty) {
            return LivePlayInfo(
              urls: ordered,
              currentQn: resolvedQn,
              qualities: qualities,
            );
          }
        }
      }

      throw Exception(
        data?['message'] ?? '获取直播间播放流失败 (code: ${data?['code']})',
      );
    } catch (e) {
      debugPrint('[LiveRepository] 获取直播流异常: $e');
      rethrow;
    }
  }

  static String _fallbackLiveQnLabel(int qn) {
    return switch (qn) {
      30000 => '杜比',
      25000 => '真彩 HDR',
      20000 => '4K',
      10000 => '原画',
      400 => '蓝光',
      250 => '超清',
      150 => '高清',
      80 => '流畅',
      _ => '画质 $qn',
    };
  }

  Future<List<String>> fetchLivePlayUrls(int roomId, {int? qn}) async {
    final info = await fetchLivePlayInfo(roomId, qn: qn);
    return info.urls;
  }

  /// 获取直播间首选播放流直链
  Future<String> fetchLivePlayUrl(int roomId, {int? qn}) async {
    final urls = await fetchLivePlayUrls(roomId, qn: qn);
    return urls.first;
  }
}

final liveRepositoryProvider = Provider<LiveRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return LiveRepository(client);
});
