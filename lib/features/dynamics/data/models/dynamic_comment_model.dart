import 'package:flutter/foundation.dart';

/// 动态详情页只读评论排序方式。
enum DynamicCommentSort {
  hot(3, '最热'),
  latest(2, '最新');

  final int mode;
  final String label;

  const DynamicCommentSort(this.mode, this.label);
}

/// 动态详情页单条只读评论（含内联 2~3 条热门子回复）。
@immutable
class DynamicCommentItem {
  final String rpid;
  final int mid;
  final String uname;
  final String avatar;
  final bool isVip;
  final String message;
  final List<String> pictures;
  final int likeCount;
  final int replyCount;
  final int ctime;
  final String timeDesc;
  final String location;
  final bool isTop;
  final bool upLiked;
  final List<DynamicCommentItem> subReplies;

  const DynamicCommentItem({
    required this.rpid,
    this.mid = 0,
    this.uname = '',
    this.avatar = '',
    this.isVip = false,
    this.message = '',
    this.pictures = const <String>[],
    this.likeCount = 0,
    this.replyCount = 0,
    this.ctime = 0,
    this.timeDesc = '',
    this.location = '',
    this.isTop = false,
    this.upLiked = false,
    this.subReplies = const <DynamicCommentItem>[],
  });

  factory DynamicCommentItem.fromJson(
    Map<String, dynamic> json, {
    bool isTop = false,
    int depth = 0,
  }) {
    final member = _asMap(json['member']);
    final content = _asMap(json['content']);
    final replyControl = _asMap(json['reply_control']);
    final upAction = _asMap(json['up_action']);
    final vip = _asMap(member?['vip']);

    final rawPics = content?['pictures'];
    final pictures = <String>[];
    if (rawPics is List) {
      for (final p in rawPics) {
        final pm = _asMap(p);
        final url = _asString(pm?['img_src']);
        if (url.isNotEmpty) {
          pictures.add(url);
        }
      }
    }

    final rawSub = json['replies'];
    final subReplies = <DynamicCommentItem>[];
    if (depth == 0 && rawSub is List) {
      for (final sub in rawSub.take(3)) {
        final sm = _asMap(sub);
        if (sm != null) {
          subReplies.add(
            DynamicCommentItem.fromJson(sm, depth: depth + 1),
          );
        }
      }
    }

    return DynamicCommentItem(
      rpid: _asString(json['rpid_str']).isNotEmpty
          ? _asString(json['rpid_str'])
          : _asString(json['rpid']),
      mid: _asInt(member?['mid']),
      uname: _asString(member?['uname']),
      avatar: _asString(member?['avatar']),
      isVip: _asInt(vip?['vipStatus']) == 1,
      message: _asString(content?['message']),
      pictures: pictures,
      likeCount: _asInt(json['like']),
      replyCount: _asInt(json['rcount']),
      ctime: _asInt(json['ctime']),
      timeDesc: _asString(replyControl?['time_desc']),
      location: _asString(replyControl?['location']),
      isTop: isTop,
      upLiked: upAction?['like'] == true,
      subReplies: subReplies,
    );
  }
}

/// 分页评论结果。
@immutable
class DynamicCommentPage {
  final List<DynamicCommentItem> items;
  final int totalCount;
  final String nextOffset;
  final int nextCursor;
  final bool isEnd;

  const DynamicCommentPage({
    this.items = const <DynamicCommentItem>[],
    this.totalCount = 0,
    this.nextOffset = '',
    this.nextCursor = 0,
    this.isEnd = true,
  });

  factory DynamicCommentPage.fromJson(
    Map<String, dynamic> data, {
    bool includeTopReplies = false,
  }) {
    final cursor = _asMap(data['cursor']);
    final pagination = _asMap(cursor?['pagination_reply']);
    final items = <DynamicCommentItem>[];
    final seenRpids = <String>{};

    void addRaw(dynamic raw, {required bool isTop}) {
      final map = _asMap(raw);
      if (map == null) return;
      final item = DynamicCommentItem.fromJson(map, isTop: isTop);
      if (item.rpid.isNotEmpty && !seenRpids.add(item.rpid)) {
        return;
      }
      items.add(item);
    }

    if (includeTopReplies) {
      final topReplies = data['top_replies'];
      if (topReplies is List) {
        for (final raw in topReplies) {
          addRaw(raw, isTop: true);
        }
      }
    }

    final replies = data['replies'];
    if (replies is List) {
      for (final raw in replies) {
        addRaw(raw, isTop: false);
      }
    }

    final isEnd = cursor?['is_end'] == true || items.isEmpty;
    return DynamicCommentPage(
      items: items,
      totalCount: _asInt(cursor?['all_count']),
      nextOffset: _asString(pagination?['next_offset']),
      nextCursor: _asInt(cursor?['next']),
      isEnd: isEnd,
    );
  }
}

Map<String, dynamic>? _asMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((key, item) => MapEntry(key.toString(), item));
  }
  return null;
}

String _asString(dynamic value) {
  if (value == null) return '';
  if (value is String) return value;
  if (value is num || value is bool) return value.toString();
  return '';
}

int _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}
