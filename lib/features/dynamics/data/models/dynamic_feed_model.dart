import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'generated/dynamic_feed_model.freezed.dart';

enum DynamicCardKind {
  video,
  bangumi,
  live,
  image,
  article,
  text,
  forward,
  unknown,
}

extension DynamicCardKindLabel on DynamicCardKind {
  String get label => switch (this) {
    DynamicCardKind.video => '投稿',
    DynamicCardKind.bangumi => '番剧',
    DynamicCardKind.live => '直播',
    DynamicCardKind.image => '图文',
    DynamicCardKind.article => '专栏',
    DynamicCardKind.text => '动态',
    DynamicCardKind.forward => '转发',
    DynamicCardKind.unknown => '动态',
  };
}

@freezed
abstract class DynamicAuthor with _$DynamicAuthor {
  const factory DynamicAuthor({
    @Default(0) int mid,
    @Default('') String name,
    @Default('') String face,
    @Default('') String pubTime,
    @Default('') String pubAction,
    @Default(false) bool isVip,
  }) = _DynamicAuthor;

  factory DynamicAuthor.fromJson(Map<String, dynamic> json) {
    final vip = _asMap(json['vip']);
    return DynamicAuthor(
      mid: _asInt(json['mid']),
      name: _asString(json['name']),
      face: _asString(json['face']),
      pubTime: _asString(json['pub_time']),
      pubAction: _asString(json['pub_action']),
      isVip: _asInt(vip?['status']) > 0,
    );
  }
}

@freezed
abstract class DynamicImage with _$DynamicImage {
  const factory DynamicImage({
    @Default('') String url,
    @Default(0) int width,
    @Default(0) int height,
  }) = _DynamicImage;
}

@immutable
class DynamicUpPortalItem {
  final int mid;
  final String uname;
  final String face;
  final bool hasUpdate;

  const DynamicUpPortalItem({
    required this.mid,
    required this.uname,
    this.face = '',
    this.hasUpdate = false,
  });

  factory DynamicUpPortalItem.fromJson(Map<String, dynamic> json) {
    return DynamicUpPortalItem(
      mid: _asInt(json['mid']),
      uname: _asString(json['uname']),
      face: _asString(json['face']),
      hasUpdate: _asBool(json['has_update']),
    );
  }
}

@freezed
abstract class DynamicVideoAttachment with _$DynamicVideoAttachment {
  const factory DynamicVideoAttachment({
    @Default('') String bvid,
    @Default(0) int seasonId,
    @Default(0) int epId,
    @Default('') String title,
    @Default('') String cover,
    @Default('') String durationText,
    @Default(0) int playCount,
    @Default(0) int danmakuCount,
  }) = _DynamicVideoAttachment;
}

@freezed
abstract class DynamicLiveAttachment with _$DynamicLiveAttachment {
  const factory DynamicLiveAttachment({
    @Default(0) int roomId,
    @Default('') String title,
    @Default('') String cover,
    @Default('') String areaName,
    @Default(0) int online,
  }) = _DynamicLiveAttachment;
}

@freezed
abstract class DynamicFeedItem with _$DynamicFeedItem {
  const DynamicFeedItem._();

  const factory DynamicFeedItem({
    @Default('') String id,
    @Default('') String type,
    @Default(DynamicCardKind.unknown) DynamicCardKind kind,
    DynamicAuthor? author,
    @Default('') String description,
    @Default('') String articleTitle,
    @Default('') String topic,
    @Default(<DynamicImage>[]) List<DynamicImage> images,
    DynamicVideoAttachment? video,
    DynamicLiveAttachment? live,
    DynamicAuthor? originalAuthor,
    @Default('') String originalDescription,
    DynamicFeedItem? originalItem,
    @Default('') String commentIdStr,
    @Default(0) int commentType,
    @Default(0) int commentCount,
    @Default(0) int forwardCount,
    @Default(0) int likeCount,
    @Default(0) int publishedAt,
  }) = _DynamicFeedItem;

  /// 若自身无视频附件但转发了视频动态，则透出被转发的原视频。
  DynamicVideoAttachment? get effectiveVideo => video ?? originalItem?.video;

  /// 若自身无直播附件但转发了直播动态，则透出被转发的原直播间。
  DynamicLiveAttachment? get effectiveLive => live ?? originalItem?.live;

  /// 优先自身图片列表，转发纯文字转发图文时透出原图文图片列表。
  List<DynamicImage> get effectiveImages =>
      images.isNotEmpty ? images : (originalItem?.images ?? const <DynamicImage>[]);

  /// 视频类（含转发视频/番剧）直接进入全屏播放器，不进入评论页。
  bool get opensVideoPlayer =>
      (effectiveVideo?.bvid.isNotEmpty ?? false) ||
      (effectiveVideo?.seasonId ?? 0) > 0;

  /// 直播类（含转发直播）直接进入直播间播放器，不进入评论页。
  bool get opensLivePlayer => (effectiveLive?.roomId ?? 0) > 0;

  /// 文字、图文、专栏及转发非视频动态统一进入独立全屏详情页（左侧文图 + 右侧只读评论）。
  bool get opensDetailPage => !opensVideoPlayer && !opensLivePlayer;

  /// 评论接口使用的 oid（优先 `basic.comment_id_str`）。
  String get resolvedCommentOid => commentIdStr.isNotEmpty ? commentIdStr : id;

  /// 评论接口使用的 type（优先 `basic.comment_type`）。
  int get resolvedCommentType {
    if (commentType > 0) return commentType;
    return switch (kind) {
      DynamicCardKind.image => 11,
      DynamicCardKind.article => 12,
      _ => 17,
    };
  }

  factory DynamicFeedItem.fromJson(Map<String, dynamic> json) {
    return _parseDynamicItem(json, depth: 0);
  }
}

DynamicFeedItem _parseDynamicItem(
  Map<String, dynamic> json, {
  required int depth,
}) {
  final modules = _asMap(json['modules']) ?? const <String, dynamic>{};
  final moduleDynamic =
      _asMap(modules['module_dynamic']) ?? const <String, dynamic>{};
  final major = _asMap(moduleDynamic['major']) ?? const <String, dynamic>{};
  final desc = _asMap(moduleDynamic['desc']) ?? const <String, dynamic>{};
  final stat = _asMap(modules['module_stat']) ?? const <String, dynamic>{};
  final basic = _asMap(json['basic']) ?? const <String, dynamic>{};
  final archive = _asMap(major['archive']);
  final ugcSeason = _asMap(major['ugc_season']);
  final pgc = _asMap(major['pgc']);
  final opus = _asMap(major['opus']);
  final draw = _asMap(major['draw']);
  final liveRcmd = _asMap(major['live_rcmd']);
  final live = _asMap(major['live']);
  final none = _asMap(major['none']);
  final original = _asMap(json['orig']);
  final originalModules = _asMap(original?['modules']);
  final originalDynamic = _asMap(originalModules?['module_dynamic']);
  final originalDesc = _asMap(originalDynamic?['desc']);
  final topic = _asMap(moduleDynamic['topic']);

  final author = DynamicAuthor.fromJson(
    _asMap(modules['module_author']) ?? const <String, dynamic>{},
  );
  final originalAuthorMap = _asMap(originalModules?['module_author']);
  final originalAuthor = originalAuthorMap == null
      ? null
      : DynamicAuthor.fromJson(originalAuthorMap);
  final originalItem = (original != null && depth < 1)
      ? _parseDynamicItem(original, depth: depth + 1)
      : null;
  final type = _asString(json['type']);
  final kind = _kindForType(type, archive, liveRcmd, live, opus, draw);
  final images = _imagesFromMajor(major);
  final video = _videoFromMajor(archive, ugcSeason, pgc);
  final liveAttachment = _liveFromMajor(liveRcmd, live);
  final publishedAt = _asInt(
    (_asMap(modules['module_author']) ?? const {})['pub_ts'],
  );
  final fallbackId = [
    author.mid,
    publishedAt,
    type,
  ].where((part) => part.toString().isNotEmpty).join('.');
  final description = _firstNonEmpty([
    _asString(desc['text']),
    _asString(_asMap(opus?['summary'])?['text']),
    _asString(none?['tips']),
  ]);

  return DynamicFeedItem(
    id: _firstNonEmpty([_asString(json['id_str']), fallbackId]),
    type: type,
    kind: kind,
    author: author,
    description: description,
    articleTitle: _asString(opus?['title']),
    topic: _asString(topic?['name']),
    images: images,
    video: video,
    live: liveAttachment,
    originalAuthor: originalAuthor,
    originalDescription: _asString(originalDesc?['text']),
    originalItem: originalItem,
    commentIdStr: _asString(basic['comment_id_str']),
    commentType: _asInt(basic['comment_type']),
    commentCount: _count(_asMap(stat['comment'])?['count']),
    forwardCount: _count(_asMap(stat['forward'])?['count']),
    likeCount: _count(_asMap(stat['like'])?['count']),
    publishedAt: publishedAt,
  );
}

@freezed
abstract class DynamicFeedPage with _$DynamicFeedPage {
  const factory DynamicFeedPage({
    @Default(<DynamicFeedItem>[]) List<DynamicFeedItem> items,
    @Default('') String offset,
    @Default(false) bool hasMore,
  }) = _DynamicFeedPage;

  factory DynamicFeedPage.fromJson(Map<String, dynamic> json) {
    final rawItems = _asList(json['items']);
    return DynamicFeedPage(
      items: rawItems
          .map(_asMap)
          .whereType<Map<String, dynamic>>()
          .map(DynamicFeedItem.fromJson)
          .toList(growable: false),
      offset: _asString(json['offset']),
      hasMore: _asBool(json['has_more']),
    );
  }
}

DynamicCardKind _kindForType(
  String type,
  Map<String, dynamic>? archive,
  Map<String, dynamic>? liveRcmd,
  Map<String, dynamic>? live,
  Map<String, dynamic>? opus,
  Map<String, dynamic>? draw,
) {
  if (type == 'DYNAMIC_TYPE_LIVE_RCMD' || liveRcmd != null || live != null) {
    return DynamicCardKind.live;
  }
  if (type == 'DYNAMIC_TYPE_PGC_UNION' || type == 'DYNAMIC_TYPE_PGC') {
    return DynamicCardKind.bangumi;
  }
  if (type == 'DYNAMIC_TYPE_AV' ||
      type == 'DYNAMIC_TYPE_UGC_SEASON' ||
      archive != null) {
    return DynamicCardKind.video;
  }
  if (type == 'DYNAMIC_TYPE_DRAW' || draw != null) {
    return DynamicCardKind.image;
  }
  if (type == 'DYNAMIC_TYPE_ARTICLE' ||
      type == 'DYNAMIC_TYPE_OPUS' ||
      opus != null) {
    return DynamicCardKind.article;
  }
  if (type == 'DYNAMIC_TYPE_FORWARD') {
    return DynamicCardKind.forward;
  }
  if (type == 'DYNAMIC_TYPE_WORD') {
    return DynamicCardKind.text;
  }
  return DynamicCardKind.unknown;
}

List<DynamicImage> _imagesFromMajor(Map<String, dynamic> major) {
  final draw = _asMap(major['draw']);
  final opus = _asMap(major['opus']);
  final drawItems = _asList(draw?['items']);
  final opusPics = _asList(opus?['pics']);
  final images = <DynamicImage>[];

  for (final raw in [...drawItems, ...opusPics]) {
    final image = _asMap(raw);
    if (image == null) continue;
    final url = _firstNonEmpty([
      _asString(image['url']),
      _asString(image['src']),
    ]);
    if (url.isEmpty) continue;
    images.add(
      DynamicImage(
        url: url,
        width: _asInt(image['width']),
        height: _asInt(image['height']),
      ),
    );
  }
  return images;
}

DynamicVideoAttachment? _videoFromMajor(
  Map<String, dynamic>? archive,
  Map<String, dynamic>? ugcSeason,
  Map<String, dynamic>? pgc,
) {
  final source = archive ?? ugcSeason ?? pgc;
  if (source == null) return null;
  final stat = _asMap(source['stat']);
  final seasonId = _firstPositive([
    _asInt(pgc?['season_id']),
    _asInt(source['season_id']),
  ]);
  final epId = _firstPositive([
    _asInt(pgc?['epid']),
    _asInt(source['epid']),
  ]);
  final attachment = DynamicVideoAttachment(
    bvid: _asString(source['bvid']),
    seasonId: seasonId,
    epId: epId,
    title: _asString(source['title']),
    cover: _asString(source['cover']),
    durationText: _asString(source['duration_text']),
    playCount: _asCount(stat?['play']),
    danmakuCount: _asCount(stat?['danmaku']),
  );
  if (attachment.title.isEmpty &&
      attachment.cover.isEmpty &&
      attachment.bvid.isEmpty &&
      attachment.seasonId <= 0) {
    return null;
  }
  return attachment;
}

DynamicLiveAttachment? _liveFromMajor(
  Map<String, dynamic>? liveRcmd,
  Map<String, dynamic>? live,
) {
  final livePlayInfo = _decodeLivePlayInfo(liveRcmd?['content']);
  final roomId = _firstPositive([
    _asInt(livePlayInfo?['room_id']),
    _asInt(live?['id']),
  ]);
  final title = _firstNonEmpty([
    _asString(livePlayInfo?['title']),
    _asString(live?['title']),
  ]);
  final cover = _firstNonEmpty([
    _asString(livePlayInfo?['cover']),
    _asString(live?['cover']),
  ]);
  if (roomId <= 0 && title.isEmpty && cover.isEmpty) return null;
  return DynamicLiveAttachment(
    roomId: roomId,
    title: title,
    cover: cover,
    areaName: _asString(livePlayInfo?['area_name']),
    online: _asCount(livePlayInfo?['online']),
  );
}

Map<String, dynamic>? _decodeLivePlayInfo(dynamic rawContent) {
  final content = _asString(rawContent);
  if (content.isEmpty) return null;
  try {
    final decoded = jsonDecode(content);
    final root = _asMap(decoded);
    return _asMap(root?['live_play_info']);
  } catch (_) {
    return null;
  }
}

Map<String, dynamic>? _asMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((key, item) => MapEntry(key.toString(), item));
  }
  return null;
}

List<dynamic> _asList(dynamic value) {
  return value is List ? value : const <dynamic>[];
}

int _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) {
    return int.tryParse(value) ?? double.tryParse(value)?.toInt() ?? 0;
  }
  return 0;
}

int _asCount(dynamic value) {
  if (value is num) return value.toInt().abs();
  if (value is! String) return 0;
  final normalized = value.trim().replaceAll(',', '');
  if (normalized.isEmpty) return 0;
  var multiplier = 1;
  var numericPart = normalized;
  if (normalized.endsWith('亿')) {
    multiplier = 100000000;
    numericPart = normalized.substring(0, normalized.length - 1);
  } else if (normalized.endsWith('万')) {
    multiplier = 10000;
    numericPart = normalized.substring(0, normalized.length - 1);
  }
  final numeric = double.tryParse(numericPart);
  if (numeric == null) return 0;
  return (numeric * multiplier).round().abs();
}

String _asString(dynamic value) {
  if (value == null) return '';
  if (value is String) return value;
  if (value is num || value is bool) return value.toString();
  return '';
}

bool _asBool(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final normalized = value.toLowerCase();
    return normalized == 'true' || normalized == '1';
  }
  return false;
}

int _count(dynamic value) => _asCount(value);

String _firstNonEmpty(Iterable<String> values) {
  for (final value in values) {
    if (value.isNotEmpty) return value;
  }
  return '';
}

int _firstPositive(Iterable<int> values) {
  for (final value in values) {
    if (value > 0) return value;
  }
  return 0;
}
