/// B 站流媒体 CDN 解析与 PCDN/MCDN 清洗工具
/// 解决电视盒子与路由器拦截 MCDN (:8082 等非标端口) 导致 ffurl_read 报错 0xffffff92 的问题
class VideoUrlResolver {
  /// 官方稳定高速 CDN 镜像 (腾讯云 upos 镜像，全国各大运营商连通性极高)
  static const String defaultCdnHost = 'upos-sz-mirrorcos.bilivideo.com';

  /// 判断是否为 PCDN / MCDN / 边缘小运营商不稳定节点
  static bool isMcdnOrPcdn(String url) {
    if (url.isEmpty) return false;
    final lower = url.toLowerCase();
    return lower.contains('.mcdn.bilivideo') ||
        lower.contains('szbdyd.com') ||
        lower.contains(':8082') ||
        lower.contains(':8000') ||
        RegExp(r'^https?://\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}').hasMatch(lower);
  }

  /// 从音视频轨数据中生成有序 CDN 候选地址。
  ///
  /// 有效 [backupUrl] 通常指向更稳定的 upgcxcode 地址，因此优先于 [baseUrl]；
  /// MCDN/PCDN 地址清洗后作为最后回退。返回值已去重且不会包含空地址。
  static List<String> resolveUrls(Map<String, dynamic> track) {
    final candidates = <String>[];

    void add(String? rawUrl) {
      final cleaned = cleanUrl(rawUrl ?? '');
      if (cleaned.isNotEmpty && !candidates.contains(cleaned)) {
        candidates.add(cleaned);
      }
    }

    final backups = _readBackupUrls(track);
    final base = (track['baseUrl'] ?? track['base_url'])?.toString();

    for (final backup in backups) {
      if (!isMcdnOrPcdn(backup)) {
        add(backup);
      }
    }
    if (base != null && !isMcdnOrPcdn(base)) {
      add(base);
    }
    for (final backup in backups) {
      if (isMcdnOrPcdn(backup)) {
        add(backup);
      }
    }
    if (base != null && isMcdnOrPcdn(base)) {
      add(base);
    }

    return List<String>.unmodifiable(candidates);
  }

  /// 从任意原始地址序列生成去重后的 CDN 候选地址。
  static List<String> normalizeUrls(Iterable<String> rawUrls) {
    final candidates = <String>[];
    for (final rawUrl in rawUrls) {
      final cleaned = cleanUrl(rawUrl);
      if (cleaned.isNotEmpty && !candidates.contains(cleaned)) {
        candidates.add(cleaned);
      }
    }
    return List<String>.unmodifiable(candidates);
  }

  /// 返回当前轨道首选 CDN 地址；无候选时返回空字符串。
  static String resolveUrl(Map<String, dynamic> track) {
    final candidates = resolveUrls(track);
    return candidates.isEmpty ? '' : candidates.first;
  }

  static List<String> _readBackupUrls(Map<String, dynamic> track) {
    final rawBackups = track['backupUrl'] ?? track['backup_url'];
    if (rawBackups is List) {
      return rawBackups
          .whereType<Object>()
          .map((value) => value.toString())
          .where((value) => value.isNotEmpty)
          .toList(growable: false);
    }
    if (rawBackups is String && rawBackups.isNotEmpty) {
      return <String>[rawBackups];
    }
    return const <String>[];
  }

  /// 清洗 URL：若属于 MCDN/PCDN 或带非标端口，替换为官方稳定镜像
  static String cleanUrl(String rawUrl) {
    if (rawUrl.isEmpty) return '';

    try {
      final uri = Uri.parse(rawUrl);

      // 若包含 MCDN、szbdyd 或 8082 端口，强制替换为官方高速镜像
      if (isMcdnOrPcdn(rawUrl)) {
        String targetHost = defaultCdnHost;
        final xyUsource = uri.queryParameters['xy_usource'];
        if (xyUsource != null &&
            xyUsource.isNotEmpty &&
            !xyUsource.contains('mcdn')) {
          targetHost = xyUsource;
        }

        return uri
            .replace(scheme: 'https', host: targetHost, port: 443)
            .toString();
      }

      return rawUrl;
    } catch (_) {
      return rawUrl;
    }
  }
}
