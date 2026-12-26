import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/api_client.dart';
import '../models/dynamic_comment_model.dart';
import '../models/dynamic_feed_model.dart';

class DynamicsApiException implements Exception {
  final int code;
  final String message;

  const DynamicsApiException({required this.code, required this.message});

  @override
  String toString() => message;
}

class DynamicsLoginRequiredException extends DynamicsApiException {
  const DynamicsLoginRequiredException()
    : super(code: -101, message: '登录后查看关注动态');
}

class DynamicsRepository {
  final ApiClient _apiClient;

  const DynamicsRepository(this._apiClient);

  Future<DynamicFeedPage> fetchFollowingDynamics({
    String offset = '',
    int? hostMid,
  }) async {
    final query = <String, dynamic>{
      'type': 'all',
      'timezone_offset': '-480',
      'offset': offset,
      'features': 'itemOpusStyle',
      if (hostMid != null && hostMid > 0) 'host_mid': hostMid.toString(),
    };
    final response = await _apiClient.get<Map<String, dynamic>>(
      ApiConstants.followingDynamics,
      queryParameters: query,
    );
    final body = response.data;
    if (body == null) {
      throw const DynamicsApiException(code: -1, message: '动态接口未返回数据');
    }

    final code = _readInt(body['code']);
    if (code != 0) {
      final message = _readString(body['message']);
      if (code == -101) throw const DynamicsLoginRequiredException();
      throw DynamicsApiException(
        code: code,
        message: message.isNotEmpty ? message : '动态加载失败，请稍后重试',
      );
    }

    final rawData = body['data'];
    if (rawData is! Map) {
      throw const DynamicsApiException(code: -2, message: '动态数据格式异常');
    }
    return DynamicFeedPage.fromJson(
      rawData.map((key, value) => MapEntry(key.toString(), value)),
    );
  }

  /// 拉取动态页左侧「关注 UP 主」列表（支持 `data.up_list` 为数组或 `{items: []}`）。
  Future<List<DynamicUpPortalItem>> fetchPortalUpList() async {
    try {
      final response = await _apiClient.get<Map<String, dynamic>>(
        ApiConstants.dynamicsPortal,
        queryParameters: const {'up_list_more': '1'},
      );
      final body = response.data;
      if (body == null || _readInt(body['code']) != 0) return const [];
      final data = body['data'];
      if (data is! Map) return const [];
      final rawUpList = data['up_list'];
      final List<dynamic> list;
      if (rawUpList is List) {
        list = rawUpList;
      } else if (rawUpList is Map && rawUpList['items'] is List) {
        list = rawUpList['items'] as List;
      } else {
        return const [];
      }
      return list
          .whereType<Map>()
          .map(
            (e) => DynamicUpPortalItem.fromJson(
              e.map((k, v) => MapEntry(k.toString(), v)),
            ),
          )
          .where((u) => u.mid > 0 && u.uname.isNotEmpty)
          .toList(growable: false);
    } catch (e) {
      debugPrint('[DynamicsRepository] 获取关注 UP 主列表失败: $e');
      return const [];
    }
  }

  /// 拉取单条动态完整详情（用于深链直达或补全 `comment_id_str`/`comment_type`）。
  Future<DynamicFeedItem?> fetchDynamicDetail(String dynamicId) async {
    if (dynamicId.isEmpty) return null;
    try {
      final response = await _apiClient.get<Map<String, dynamic>>(
        ApiConstants.dynamicsDetail,
        queryParameters: {
          'id': dynamicId,
          'features': 'itemOpusStyle',
        },
      );
      final body = response.data;
      if (body == null || _readInt(body['code']) != 0) return null;
      final rawData = body['data'];
      if (rawData is! Map) return null;
      final rawItem = rawData['item'];
      if (rawItem is! Map) return null;
      return DynamicFeedItem.fromJson(
        rawItem.map((k, v) => MapEntry(k.toString(), v)),
      );
    } catch (e) {
      debugPrint('[DynamicsRepository] 获取动态详情失败(id=$dynamicId): $e');
      return null;
    }
  }

  /// 拉取动态只读评论列表（优先 WBI 接口，风控/异常时降级至传统 `/x/v2/reply/main`）。
  Future<DynamicCommentPage> fetchComments({
    required String oid,
    required int type,
    DynamicCommentSort sort = DynamicCommentSort.hot,
    String paginationOffset = '',
    int nextCursor = 0,
  }) async {
    final isFirstPage = paginationOffset.isEmpty && nextCursor == 0;
    Map<String, dynamic>? body;

    try {
      final wbiRes = await _apiClient.getWbi<Map<String, dynamic>>(
        ApiConstants.replyMainWbi,
        queryParameters: {
          'oid': oid,
          'type': type,
          'mode': sort.mode,
          'plat': 1,
          'pagination_str': jsonEncode({'offset': paginationOffset}),
        },
      );
      final wbiBody = wbiRes.data;
      if (wbiBody != null && _readInt(wbiBody['code']) == 0) {
        body = wbiBody;
      } else {
        debugPrint(
          '[DynamicsRepository] WBI 评论接口返回 code=${wbiBody?['code']}，尝试降级 legacy',
        );
      }
    } on DioException catch (e) {
      debugPrint('[DynamicsRepository] WBI 评论请求异常，尝试降级 legacy: $e');
    }

    if (body == null) {
      final legacyRes = await _apiClient.get<Map<String, dynamic>>(
        ApiConstants.replyMainLegacy,
        queryParameters: {
          'oid': oid,
          'type': type,
          'mode': sort.mode,
          'next': nextCursor,
          'ps': 20,
        },
      );
      body = legacyRes.data;
    }

    if (body == null) {
      throw const DynamicsApiException(code: -1, message: '评论接口未返回数据');
    }

    final code = _readInt(body['code']);
    if (code != 0) {
      final message = _readString(body['message']);
      throw DynamicsApiException(
        code: code,
        message: message.isNotEmpty ? message : '评论加载失败，请稍后重试',
      );
    }

    final rawData = body['data'];
    if (rawData is! Map) {
      throw const DynamicsApiException(code: -2, message: '评论数据格式异常');
    }
    return DynamicCommentPage.fromJson(
      rawData.map((k, v) => MapEntry(k.toString(), v)),
      includeTopReplies: isFirstPage,
    );
  }
}

final dynamicsRepositoryProvider = Provider<DynamicsRepository>((ref) {
  return DynamicsRepository(ref.watch(apiClientProvider));
});

int _readInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}

String _readString(dynamic value) {
  if (value == null) return '';
  return value is String ? value : value.toString();
}
