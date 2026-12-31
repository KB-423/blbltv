import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../../router/route_paths.dart';

/// 全应用统一的视频媒体类型枚举（所有入口按视频类型分发对应播放器，与来源页面彻底解耦）
enum TvMediaType {
  /// 普通投稿视频（UGC）→ 统一 `TvUgcPlayer`
  ugc,

  /// 番剧 / 影视 / 纪录片 / 综艺（PGC）→ 统一 `TvPgcPlayer`
  pgc,

  /// 直播间（Live）→ 统一 `TvLivePlayer`
  live,
}

/// 全应用按视频类型统一分发播放器的调度入口。
///
/// 无论用户从推荐、热门、搜索、历史、收藏、频道、动态、追番、影视还是相关推荐点击：
/// - 稿件统一进入 [TvMediaType.ugc]（完整 UGC 悬浮控制栏、右侧透明子路由与相关推荐/UP作品）
/// - 番剧/影视统一进入 [TvMediaType.pgc]
/// - 直播统一进入 [TvMediaType.live]
class TvMediaDispatcher {
  TvMediaDispatcher._();

  /// 根据实体标识解析目标播放器类型
  static TvMediaType resolveType({
    String bvid = '',
    int seasonId = 0,
    int roomId = 0,
    bool isPgc = false,
    bool isLive = false,
  }) {
    if (isLive || roomId > 0) return TvMediaType.live;
    if (isPgc || seasonId > 0) return TvMediaType.pgc;
    return TvMediaType.ugc;
  }

  /// 解析目标播放路由路径；若参数不合法返回 `null`
  static String? resolveRoute({
    String bvid = '',
    int seasonId = 0,
    int roomId = 0,
    bool isPgc = false,
    bool isLive = false,
  }) {
    final type = resolveType(
      bvid: bvid,
      seasonId: seasonId,
      roomId: roomId,
      isPgc: isPgc,
      isLive: isLive,
    );
    return switch (type) {
      TvMediaType.live when roomId > 0 => RoutePaths.livePlayerWithRoomId(roomId),
      TvMediaType.pgc when seasonId > 0 => RoutePaths.bangumiPlayerWithSeasonId(seasonId),
      TvMediaType.ugc when bvid.isNotEmpty => RoutePaths.playerWithBvid(bvid),
      _ => null,
    };
  }

  /// 按视频类型统一打开对应播放器
  static Future<T?> open<T>(
    BuildContext context, {
    String bvid = '',
    int seasonId = 0,
    int roomId = 0,
    bool isPgc = false,
    bool isLive = false,
    Object? extra,
    bool replace = false,
  }) {
    final route = resolveRoute(
      bvid: bvid,
      seasonId: seasonId,
      roomId: roomId,
      isPgc: isPgc,
      isLive: isLive,
    );
    if (route == null) return Future<T?>.value(null);
    if (replace) {
      context.pushReplacement(route, extra: extra);
      return Future<T?>.value(null);
    }
    return context.push<T>(route, extra: extra);
  }

  /// 打开普通稿件（UGC）
  static Future<void> openUgc(
    BuildContext context,
    String bvid, {
    String? coverUrl,
    bool replace = false,
  }) => open<void>(
    context,
    bvid: bvid,
    extra: coverUrl,
    replace: replace,
  );

  /// 打开番剧 / 影视（PGC）
  static Future<void> openPgc(
    BuildContext context,
    int seasonId, {
    bool replace = false,
  }) => open<void>(context, seasonId: seasonId, isPgc: true, replace: replace);

  /// 打开直播间（Live）
  static Future<void> openLive(
    BuildContext context,
    int roomId, {
    Object? room,
    bool replace = false,
  }) => open<void>(
    context,
    roomId: roomId,
    isLive: true,
    extra: room,
    replace: replace,
  );
}
