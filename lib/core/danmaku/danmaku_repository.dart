import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/api_constants.dart';
import '../network/api_client.dart';
import 'danmaku_model.dart';

/// Bilibili 弹幕数据仓库（真实官方接口：Protobuf seg.so 为主，XML list.so 兜底）
class DanmakuRepository {
  DanmakuRepository(this._apiClient);

  final ApiClient _apiClient;

  /// B 站每个弹幕分片覆盖 6 分钟（360,000 ms）
  static const int segmentDurationMs = 360000;
  static const int _maxCachedCids = 8;

  /// 内存分片缓存：`cid -> { segmentIndex -> List<DanmakuItem> }`
  final LinkedHashMap<int, Map<int, List<DanmakuItem>>> _cache =
      LinkedHashMap<int, Map<int, List<DanmakuItem>>>();

  /// 根据播放进度（毫秒）计算 1-based 分片序号
  static int segmentIndexForMs(int positionMs) {
    if (positionMs <= 0) return 1;
    return (positionMs ~/ segmentDurationMs) + 1;
  }

  /// 获取指定 cid 与分片的弹幕列表（兼容旧调用方）
  Future<List<DanmakuItem>> fetchSegment({
    required int cid,
    required int segmentIndex,
  }) async {
    final result = await fetchSegmentResult(cid: cid, segmentIndex: segmentIndex);
    return result.items;
  }

  /// 获取指定 cid 与分片的弹幕列表及是否拉取成功（网络失败不写入空缓存，便于后续自动重试）
  Future<({List<DanmakuItem> items, bool succeeded})> fetchSegmentResult({
    required int cid,
    required int segmentIndex,
  }) async {
    if (cid <= 0 || segmentIndex <= 0) {
      return (items: const <DanmakuItem>[], succeeded: true);
    }

    final cidCache = _cache[cid];
    if (cidCache != null && cidCache.containsKey(segmentIndex)) {
      return (items: cidCache[segmentIndex]!, succeeded: true);
    }

    List<DanmakuItem> items = const [];
    var succeeded = false;
    try {
      final res = await _apiClient.dio.get<List<int>>(
        ApiConstants.danmakuWebSeg,
        queryParameters: {
          'type': 1,
          'oid': cid,
          'segment_index': segmentIndex,
        },
        options: Options(responseType: ResponseType.bytes),
      );
      succeeded = true;
      final raw = res.data;
      if (raw != null && raw.isNotEmpty) {
        items = parseDanmakuSegProtobuf(Uint8List.fromList(raw));
      }
    } catch (e) {
      debugPrint('[DanmakuRepository] seg.so 拉取失败 (cid=$cid, seg=$segmentIndex): $e');
      if (segmentIndex == 1) {
        final fallback = await _fetchXmlFallback(cid);
        if (fallback != null) {
          items = fallback;
          succeeded = true;
        }
      }
    }

    // 分片 1 若 seg.so 返回空，尝试 XML 兜底一次（兼容部分番剧/影视老接口）
    if (items.isEmpty && segmentIndex == 1) {
      final fallback = await _fetchXmlFallback(cid);
      if (fallback != null && fallback.isNotEmpty) {
        items = fallback;
        succeeded = true;
      }
    }

    if (succeeded) {
      _putCache(cid, segmentIndex, items);
    }
    return (items: items, succeeded: succeeded);
  }

  Future<List<DanmakuItem>?> _fetchXmlFallback(int cid) async {
    try {
      final res = await _apiClient.dio.get<List<int>>(
        ApiConstants.danmakuXmlList,
        queryParameters: {'oid': cid},
        options: Options(responseType: ResponseType.bytes),
      );
      final raw = res.data;
      if (raw == null || raw.isEmpty) return const [];

      final xmlString = _decodeXmlBytes(raw);
      return parseDanmakuXml(xmlString);
    } catch (e) {
      debugPrint('[DanmakuRepository] XML 兜底拉取失败 (cid=$cid): $e');
      return null;
    }
  }

  String _decodeXmlBytes(List<int> raw) {
    // 若已经是明文 XML（Dio 已自动解压），直接 UTF-8 解码
    if (raw.length > 5 && raw[0] == 0x3C) {
      return utf8.decode(raw, allowMalformed: true);
    }
    // 否则尝试 raw deflate 或标准 zlib 解压
    try {
      final inflated = ZLibDecoder(raw: true).convert(raw);
      return utf8.decode(inflated, allowMalformed: true);
    } on FormatException catch (e) {
      debugPrint('[DanmakuRepository] raw deflate 解压失败，尝试标准 zlib: $e');
      try {
        final inflated = ZLibDecoder().convert(raw);
        return utf8.decode(inflated, allowMalformed: true);
      } on FormatException catch (e2) {
        debugPrint('[DanmakuRepository] zlib 解压失败，回退 UTF-8 明文: $e2');
        return utf8.decode(raw, allowMalformed: true);
      }
    }
  }

  void _putCache(int cid, int segmentIndex, List<DanmakuItem> items) {
    final existing = _cache.remove(cid) ?? <int, List<DanmakuItem>>{};
    existing[segmentIndex] = items;
    _cache[cid] = existing;
    while (_cache.length > _maxCachedCids) {
      _cache.remove(_cache.keys.first);
    }
  }
}

final danmakuRepositoryProvider = Provider<DanmakuRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return DanmakuRepository(client);
});
