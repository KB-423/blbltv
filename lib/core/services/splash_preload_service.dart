import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../constants/api_constants.dart';
import '../network/api_client.dart';
import '../storage/storage_service.dart';

/// Bilibili 官方品牌 / 节日闪屏条目（来源：`/x/v2/splash/brand/list`）
@immutable
class SplashBrandItem {
  final int id;
  final String thumbUrl;
  final String thumbHash;
  final String logoUrl;
  final String logoHash;
  final String mode; // 'half' | 'full'
  final String thumbName;
  final bool showLogo;
  final int beginTime; // Unix seconds, 0 = 无时间窗限制
  final int endTime; // Unix seconds, 0 = 无时间窗限制

  const SplashBrandItem({
    required this.id,
    required this.thumbUrl,
    this.thumbHash = '',
    this.logoUrl = '',
    this.logoHash = '',
    this.mode = 'half',
    this.thumbName = '',
    this.showLogo = true,
    this.beginTime = 0,
    this.endTime = 0,
  });

  bool get isFullScreen => mode == 'full';

  bool isActiveAt(DateTime now) {
    final nowSec = now.millisecondsSinceEpoch ~/ 1000;
    if (beginTime > 0 && nowSec < beginTime) return false;
    if (endTime > 0 && nowSec > endTime) return false;
    return true;
  }

  factory SplashBrandItem.fromJson(Map<String, dynamic> json) {
    String normalizeUrl(Object? raw) {
      final s = raw?.toString().trim() ?? '';
      if (s.startsWith('http://')) {
        return 'https://${s.substring(7)}';
      }
      return s;
    }

    return SplashBrandItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      thumbUrl: normalizeUrl(json['thumb']),
      thumbHash: json['thumb_hash']?.toString() ?? '',
      logoUrl: normalizeUrl(json['logo_url']),
      logoHash: json['logo_hash']?.toString() ?? '',
      mode: json['mode']?.toString() ?? 'half',
      thumbName: json['thumb_name']?.toString() ?? '',
      showLogo: json['show_logo'] as bool? ?? true,
      beginTime: (json['begin_time'] as num?)?.toInt() ?? 0,
      endTime: (json['end_time'] as num?)?.toInt() ?? 0,
    );
  }
}

/// 已下载落盘、冷启动第 0ms 即可渲染的本地闪屏预加载配置
@immutable
class PreloadedSplashConfig {
  final int id;
  final String mode;
  final String thumbName;
  final bool showLogo;
  final String thumbFilePath;
  final String? logoFilePath;
  final int beginTime;
  final int endTime;
  final int fetchedAtMs;
  final int pullIntervalSec;

  const PreloadedSplashConfig({
    required this.id,
    required this.mode,
    required this.thumbName,
    required this.showLogo,
    required this.thumbFilePath,
    this.logoFilePath,
    this.beginTime = 0,
    this.endTime = 0,
    required this.fetchedAtMs,
    this.pullIntervalSec = 1800,
  });

  bool get isFullScreen => mode == 'full';

  bool isValidAt(DateTime now) {
    if (thumbFilePath.isEmpty) return false;
    final thumbFile = File(thumbFilePath);
    if (!thumbFile.existsSync() || thumbFile.lengthSync() <= 0) return false;
    final nowSec = now.millisecondsSinceEpoch ~/ 1000;
    if (beginTime > 0 && nowSec < beginTime) return false;
    if (endTime > 0 && nowSec > endTime) return false;
    return true;
  }

  bool get hasValidLogoFile {
    final path = logoFilePath;
    if (path == null || path.isEmpty) return false;
    final file = File(path);
    return file.existsSync() && file.lengthSync() > 0;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'mode': mode,
    'thumb_name': thumbName,
    'show_logo': showLogo,
    'thumb_file_path': thumbFilePath,
    'logo_file_path': logoFilePath,
    'begin_time': beginTime,
    'end_time': endTime,
    'fetched_at_ms': fetchedAtMs,
    'pull_interval_sec': pullIntervalSec,
  };

  static PreloadedSplashConfig? tryFromJsonString(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return PreloadedSplashConfig(
        id: (decoded['id'] as num?)?.toInt() ?? 0,
        mode: decoded['mode']?.toString() ?? 'half',
        thumbName: decoded['thumb_name']?.toString() ?? '',
        showLogo: decoded['show_logo'] as bool? ?? true,
        thumbFilePath: decoded['thumb_file_path']?.toString() ?? '',
        logoFilePath: decoded['logo_file_path']?.toString(),
        beginTime: (decoded['begin_time'] as num?)?.toInt() ?? 0,
        endTime: (decoded['end_time'] as num?)?.toInt() ?? 0,
        fetchedAtMs: (decoded['fetched_at_ms'] as num?)?.toInt() ?? 0,
        pullIntervalSec: (decoded['pull_interval_sec'] as num?)?.toInt() ?? 1800,
      );
    } on FormatException catch (e) {
      debugPrint('[SplashPreload] 缓存元数据解析失败: $e');
      return null;
    }
  }
}

/// Bilibili 品牌与节日闪屏预加载服务
///
/// - 接入官方 `/x/v2/splash/brand/list` 接口获取节日与 2233 品牌闪屏资源；
/// - 后台预下载到本地缓存目录，下次冷启动 0ms 零延迟渲染；
/// - 离线或尚未预加载时无感回退至随包内置的 2233 插画与粉色 `bilibili` 字标。
class SplashPreloadService {
  static const String _androidAppKey = '1d8b6e7d45233436';
  static const String _androidAppSec = '560c52ccd288fed045859ed18bffd973';
  static const String _cacheDirName = 'bili_tv_splash';

  final ApiClient _apiClient;
  final StorageService _storageService;
  @visibleForTesting
  final Future<Directory> Function()? cacheDirProvider;

  SplashPreloadService(
    this._apiClient,
    this._storageService, {
    this.cacheDirProvider,
  });

  /// 冷启动快速读取已落盘的有效预加载闪屏（同步校验文件存在与有效期，不阻塞网络）
  static PreloadedSplashConfig? loadValidCached(
    StorageService storage, {
    DateTime? now,
  }) {
    final config = PreloadedSplashConfig.tryFromJsonString(
      storage.splashCacheJson,
    );
    if (config == null) return null;
    final current = now ?? DateTime.now();
    return config.isValidAt(current) ? config : null;
  }

  /// 生成 Bilibili Android App 签名参数（MD5）
  @visibleForTesting
  static Map<String, String> buildSignedParams({
    required int timestampSec,
    int screenWidth = 1920,
    int screenHeight = 1080,
  }) {
    final params = <String, String>{
      'appkey': _androidAppKey,
      'build': '8400300',
      'mobi_app': 'android',
      'platform': 'android',
      'screen_height': '$screenHeight',
      'screen_width': '$screenWidth',
      'ts': '$timestampSec',
    };
    final sortedKeys = params.keys.toList()..sort();
    final query = sortedKeys
        .map((k) => '$k=${Uri.encodeQueryComponent(params[k]!)}')
        .join('&');
    final sign = md5.convert(utf8.encode('$query$_androidAppSec')).toString();
    return {...params, 'sign': sign};
  }

  /// 按优先级从服务端下发的 `preload` 与 `list` 中选出当前应展示的动态闪屏：
  /// 1. 服务端 `preload` 中命中的当前时间窗活动闪屏；
  /// 2. 命中当前日期的官方节日闪屏（元旦、妇女节、劳动节、B站周年庆、万圣节、圣诞节等）；
  /// 3. 非节日普通日返回 `null`，直接使用随包内置的高清无锯齿 2233 插画与矢量粉色 `bilibili` 字标，
  ///    避免用低分辨率手机端 WebP 覆盖大屏高清默认闪屏。
  @visibleForTesting
  static SplashBrandItem? selectActiveSplash({
    required List<SplashBrandItem> items,
    List<SplashBrandItem> preload = const [],
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final validPreload = preload
        .where((e) => e.thumbUrl.isNotEmpty && e.isActiveAt(current))
        .toList();
    if (validPreload.isNotEmpty) {
      return validPreload.first;
    }

    final validItems = items
        .where((e) => e.thumbUrl.isNotEmpty && e.isActiveAt(current))
        .toList();
    if (validItems.isEmpty) return null;

    // 匹配公历节日窗口（优先取最新版本的节日闪屏，例如圣诞节2.0优先于圣诞节1.0）
    final festivalKeywords = _festivalKeywordsForDate(current);
    for (final keyword in festivalKeywords) {
      final matched = validItems
          .where((e) => e.thumbName.contains(keyword))
          .toList()
        ..sort((a, b) => b.id.compareTo(a.id));
      if (matched.isNotEmpty) {
        return matched.first;
      }
    }

    return null;
  }

  static List<String> _festivalKeywordsForDate(DateTime date) {
    final m = date.month;
    final d = date.day;
    if (m == 1 && d >= 1 && d <= 3) return const ['元旦'];
    if (m == 3 && d == 8) return const ['妇女节'];
    if (m == 5 && d >= 1 && d <= 5) return const ['劳动节'];
    if (m == 6 && d >= 25 && d <= 27) return const ['周年'];
    if ((m == 10 && d >= 30) || (m == 11 && d == 1)) return const ['万圣节'];
    if (m == 12 && d >= 24 && d <= 26) return const ['圣诞节'];
    return const [];
  }

  /// 后台静默拉取官方品牌/节日闪屏列表并预下载到本地磁盘，供下次冷启动即时展示
  Future<PreloadedSplashConfig?> refreshAndPreload({
    bool force = false,
    DateTime? now,
  }) async {
    final current = now ?? DateTime.now();
    final existing = PreloadedSplashConfig.tryFromJsonString(
      _storageService.splashCacheJson,
    );

    if (!force && existing != null && existing.isValidAt(current)) {
      final elapsedSec =
          (current.millisecondsSinceEpoch - existing.fetchedAtMs) ~/ 1000;
      if (elapsedSec >= 0 && elapsedSec < existing.pullIntervalSec) {
        return existing;
      }
    }

    try {
      final ts = current.millisecondsSinceEpoch ~/ 1000;
      final res = await _apiClient.get<Map<String, dynamic>>(
        ApiConstants.splashBrandList,
        queryParameters: buildSignedParams(timestampSec: ts),
      );
      final body = res.data;
      if (body == null || body['code'] != 0 || body['data'] is! Map) {
        return existing;
      }
      final data = Map<String, dynamic>.from(body['data'] as Map);
      final pullInterval = (data['pull_interval'] as num?)?.toInt() ?? 1800;

      final listRaw = data['list'] as List<dynamic>? ?? const [];
      final preloadRaw = data['preload'] as List<dynamic>? ?? const [];

      final items = listRaw
          .whereType<Map>()
          .map((e) => SplashBrandItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final preloadItems = preloadRaw
          .whereType<Map>()
          .map((e) => SplashBrandItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      final selected = selectActiveSplash(
        items: items,
        preload: preloadItems,
        now: current,
      );
      if (selected == null) return existing;

      final cacheDir = await _resolveCacheDir();
      final thumbPath = await _downloadAsset(
        cacheDir: cacheDir,
        url: selected.thumbUrl,
        fileStem: 'splash_${selected.id}_${selected.thumbHash.isNotEmpty ? selected.thumbHash : 'thumb'}',
      );
      if (thumbPath == null) return existing;

      String? logoPath;
      if (selected.showLogo && selected.logoUrl.isNotEmpty) {
        logoPath = await _downloadAsset(
          cacheDir: cacheDir,
          url: selected.logoUrl,
          fileStem: 'logo_${selected.logoHash.isNotEmpty ? selected.logoHash : selected.id}',
        );
      }

      final config = PreloadedSplashConfig(
        id: selected.id,
        mode: selected.mode,
        thumbName: selected.thumbName,
        showLogo: selected.showLogo,
        thumbFilePath: thumbPath,
        logoFilePath: logoPath,
        beginTime: selected.beginTime,
        endTime: selected.endTime,
        fetchedAtMs: current.millisecondsSinceEpoch,
        pullIntervalSec: pullInterval.clamp(600, 86400),
      );
      await _storageService.saveSplashCacheJson(jsonEncode(config.toJson()));
      await _cleanupStaleFiles(cacheDir, keepPaths: {thumbPath, ?logoPath});
      debugPrint(
        '[SplashPreload] 已预加载闪屏: id=${config.id} (${config.thumbName}, mode=${config.mode})',
      );
      return config;
    } catch (e) {
      debugPrint('[SplashPreload] 预加载官方闪屏异常: $e');
      return existing;
    }
  }

  Future<Directory> _resolveCacheDir() async {
    final base = cacheDirProvider != null
        ? await cacheDirProvider!()
        : await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, _cacheDirName));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<String?> _downloadAsset({
    required Directory cacheDir,
    required String url,
    required String fileStem,
  }) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) return null;
    final ext = p.extension(uri.path).isNotEmpty ? p.extension(uri.path) : '.png';
    final targetFile = File(p.join(cacheDir.path, '$fileStem$ext'));
    if (targetFile.existsSync() && targetFile.lengthSync() > 0) {
      return targetFile.path;
    }

    try {
      final res = await _apiClient.dio.get<List<int>>(
        url,
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = res.data;
      if (bytes == null || bytes.isEmpty) return null;
      final tmpFile = File('${targetFile.path}.tmp');
      await tmpFile.writeAsBytes(bytes, flush: true);
      await tmpFile.rename(targetFile.path);
      return targetFile.path;
    } catch (e) {
      debugPrint('[SplashPreload] 下载闪屏图片失败 ($url): $e');
      return null;
    }
  }

  Future<void> _cleanupStaleFiles(
    Directory cacheDir, {
    required Set<String> keepPaths,
  }) async {
    try {
      await for (final entity in cacheDir.list()) {
        if (entity is File && !keepPaths.contains(entity.path)) {
          await entity.delete();
        }
      }
    } catch (e) {
      debugPrint('[SplashPreload] 清理旧闪屏缓存异常: $e');
    }
  }
}

final splashPreloadServiceProvider = Provider<SplashPreloadService>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  final storage = ref.watch(storageServiceProvider);
  return SplashPreloadService(apiClient, storage);
});
