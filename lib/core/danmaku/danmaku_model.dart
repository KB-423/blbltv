import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

/// Bilibili 弹幕显示模式
enum DanmakuMode {
  /// 滚动弹幕（从右向左，B 站 mode 1/2/3）
  scroll,

  /// 底部居中固定弹幕（B 站 mode 4）
  bottom,

  /// 顶部居中固定弹幕（B 站 mode 5）
  top,
}

/// 单条弹幕数据模型
@immutable
class DanmakuItem {
  final int id;
  final int progressMs;
  final DanmakuMode mode;
  final int fontSize;
  final int color;
  final String content;
  final int weight;

  const DanmakuItem({
    required this.id,
    required this.progressMs,
    required this.mode,
    required this.fontSize,
    required this.color,
    required this.content,
    this.weight = 0,
  });

  static DanmakuMode modeFromBili(int raw) {
    switch (raw) {
      case 4:
        return DanmakuMode.bottom;
      case 5:
        return DanmakuMode.top;
      default:
        return DanmakuMode.scroll;
    }
  }
}

/// 零依赖 Protobuf 线协议解析器：解析 B 站 `/x/v2/dm/web/seg.so` (`DmSegMobileReply`)。
///
/// Protobuf 结构：
/// ```protobuf
/// message DmSegMobileReply {
///   repeated DanmakuElem elems = 1;
/// }
/// message DanmakuElem {
///   int64 id = 1;
///   int32 progress = 2; // 毫秒
///   int32 mode = 3;
///   int32 fontsize = 4;
///   uint32 color = 5;
///   string content = 7;
///   int32 weight = 11;
/// }
/// ```
List<DanmakuItem> parseDanmakuSegProtobuf(Uint8List bytes) {
  if (bytes.isEmpty) return const [];
  final reader = _ProtoReader(bytes);
  final items = <DanmakuItem>[];

  while (!reader.isAtEnd) {
    final tag = reader.readVarint();
    if (tag == null) break;
    final fieldNumber = tag >> 3;
    final wireType = tag & 0x07;

    if (fieldNumber == 1 && wireType == 2) {
      final elemBytes = reader.readBytes();
      if (elemBytes != null) {
        final item = _parseDanmakuElem(elemBytes);
        if (item != null) {
          items.add(item);
        }
      }
    } else {
      if (!reader.skipField(wireType)) break;
    }
  }

  items.sort((a, b) => a.progressMs.compareTo(b.progressMs));
  return items;
}

DanmakuItem? _parseDanmakuElem(Uint8List bytes) {
  final reader = _ProtoReader(bytes);
  int id = 0;
  int progressMs = 0;
  int mode = 1;
  int fontSize = 25;
  int rgbColor = 0xFFFFFF;
  String content = '';
  int weight = 0;

  while (!reader.isAtEnd) {
    final tag = reader.readVarint();
    if (tag == null) break;
    final fieldNumber = tag >> 3;
    final wireType = tag & 0x07;

    switch (fieldNumber) {
      case 1 when wireType == 0:
        id = reader.readVarint() ?? 0;
      case 2 when wireType == 0:
        progressMs = reader.readVarint() ?? 0;
      case 3 when wireType == 0:
        mode = reader.readVarint() ?? 1;
      case 4 when wireType == 0:
        fontSize = reader.readVarint() ?? 25;
      case 5 when wireType == 0:
        rgbColor = (reader.readVarint() ?? 0xFFFFFF) & 0x00FFFFFF;
      case 7 when wireType == 2:
        final strBytes = reader.readBytes();
        if (strBytes != null) {
          content = utf8.decode(strBytes, allowMalformed: true).trim();
        }
      case 11 when wireType == 0:
        weight = reader.readVarint() ?? 0;
      default:
        if (!reader.skipField(wireType)) return null;
    }
  }

  if (content.isEmpty) return null;
  // 跳过高级/代码弹幕 (mode >= 7)
  if (mode >= 7) return null;

  return DanmakuItem(
    id: id,
    progressMs: progressMs < 0 ? 0 : progressMs,
    mode: DanmakuItem.modeFromBili(mode),
    fontSize: fontSize.clamp(12, 48),
    color: 0xFF000000 | rgbColor,
    content: content,
    weight: weight,
  );
}

final RegExp _xmlDanmakuPattern = RegExp(
  r'<d\s+p="([^"]+)">(.*?)</d>',
  dotAll: true,
);

/// 备用解析器：解析 B 站 `/x/v1/dm/list.so` XML 弹幕
List<DanmakuItem> parseDanmakuXml(String xml) {
  if (xml.isEmpty) return const [];
  final items = <DanmakuItem>[];
  var fallbackId = 1;

  for (final match in _xmlDanmakuPattern.allMatches(xml)) {
    final attrs = match.group(1)?.split(',') ?? const [];
    final rawText = match.group(2) ?? '';
    if (attrs.length < 4 || rawText.isEmpty) continue;

    final timeSec = double.tryParse(attrs[0]) ?? 0.0;
    final mode = int.tryParse(attrs[1]) ?? 1;
    final fontSize = int.tryParse(attrs[2]) ?? 25;
    final rgbColor = (int.tryParse(attrs[3]) ?? 0xFFFFFF) & 0x00FFFFFF;
    final id = attrs.length >= 8
        ? (int.tryParse(attrs[7]) ?? fallbackId++)
        : fallbackId++;

    if (mode >= 7) continue;
    final content = _unescapeXml(rawText).trim();
    if (content.isEmpty) continue;

    items.add(
      DanmakuItem(
        id: id,
        progressMs: (timeSec * 1000).round().clamp(0, 1 << 30),
        mode: DanmakuItem.modeFromBili(mode),
        fontSize: fontSize.clamp(12, 48),
        color: 0xFF000000 | rgbColor,
        content: content,
      ),
    );
  }

  items.sort((a, b) => a.progressMs.compareTo(b.progressMs));
  return items;
}

String _unescapeXml(String input) {
  if (!input.contains('&')) return input;
  return input
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&#39;', "'")
      .replaceAll('&amp;', '&');
}

class _ProtoReader {
  final Uint8List _bytes;
  int _offset = 0;

  _ProtoReader(this._bytes);

  bool get isAtEnd => _offset >= _bytes.length;

  int? readVarint() {
    var result = 0;
    var shift = 0;
    while (_offset < _bytes.length) {
      final byte = _bytes[_offset++];
      result |= (byte & 0x7F) << shift;
      if ((byte & 0x80) == 0) return result;
      shift += 7;
      if (shift >= 64) return null;
    }
    return null;
  }

  Uint8List? readBytes() {
    final length = readVarint();
    if (length == null || length < 0 || _offset + length > _bytes.length) {
      return null;
    }
    final slice = Uint8List.sublistView(_bytes, _offset, _offset + length);
    _offset += length;
    return slice;
  }

  bool skipField(int wireType) {
    switch (wireType) {
      case 0:
        return readVarint() != null;
      case 1:
        if (_offset + 8 > _bytes.length) return false;
        _offset += 8;
        return true;
      case 2:
        return readBytes() != null;
      case 5:
        if (_offset + 4 > _bytes.length) return false;
        _offset += 4;
        return true;
      default:
        return false;
    }
  }
}
