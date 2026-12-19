import 'dart:convert';
import 'dart:typed_data';

import 'package:bili_tv/core/danmaku/danmaku_model.dart';
import 'package:bili_tv/core/danmaku/danmaku_repository.dart';
import 'package:bili_tv/core/danmaku/tv_danmaku_overlay.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _encodeVarint(int value) {
  final out = <int>[];
  var v = value;
  while (true) {
    if ((v & ~0x7F) == 0) {
      out.add(v);
      break;
    }
    out.add((v & 0x7F) | 0x80);
    v = v >>> 7;
  }
  return Uint8List.fromList(out);
}

Uint8List _encodeFieldVarint(int fieldNumber, int value) {
  final tag = (fieldNumber << 3) | 0;
  return Uint8List.fromList([..._encodeVarint(tag), ..._encodeVarint(value)]);
}

Uint8List _encodeFieldBytes(int fieldNumber, List<int> payload) {
  final tag = (fieldNumber << 3) | 2;
  return Uint8List.fromList([..._encodeVarint(tag), ..._encodeVarint(payload.length), ...payload]);
}

Uint8List _buildElem({
  required int id,
  required int progressMs,
  required int mode,
  required int fontSize,
  required int rgbColor,
  required String content,
  int weight = 5,
}) {
  final body = <int>[
    ..._encodeFieldVarint(1, id),
    ..._encodeFieldVarint(2, progressMs),
    ..._encodeFieldVarint(3, mode),
    ..._encodeFieldVarint(4, fontSize),
    ..._encodeFieldVarint(5, rgbColor),
    ..._encodeFieldBytes(7, utf8.encode(content)),
    ..._encodeFieldVarint(11, weight),
  ];
  return _encodeFieldBytes(1, body);
}

class _FakeDanmakuRepository implements DanmakuRepository {
  final List<DanmakuItem> items;
  int fetchCount = 0;

  _FakeDanmakuRepository(this.items);

  @override
  Future<List<DanmakuItem>> fetchSegment({required int cid, required int segmentIndex}) async {
    fetchCount++;
    return items;
  }

  @override
  Future<({List<DanmakuItem> items, bool succeeded})> fetchSegmentResult({
    required int cid,
    required int segmentIndex,
  }) async {
    fetchCount++;
    return (items: items, succeeded: true);
  }
}

void main() {
  test('parseDanmakuSegProtobuf decodes, filters mode>=7, and sorts by time', () {
    final payload = Uint8List.fromList([
      ..._buildElem(
        id: 200,
        progressMs: 12500,
        mode: 5,
        fontSize: 25,
        rgbColor: 0xFB7299,
        content: '顶部高能弹幕',
        weight: 9,
      ),
      ..._buildElem(
        id: 100,
        progressMs: 3200,
        mode: 1,
        fontSize: 25,
        rgbColor: 0xFFFFFF,
        content: '前方高能',
      ),
      ..._buildElem(
        id: 300,
        progressMs: 5000,
        mode: 4,
        fontSize: 18,
        rgbColor: 0x00FF00,
        content: '底部字幕',
      ),
      // 高级代码弹幕 mode=7 应被过滤
      ..._buildElem(
        id: 400,
        progressMs: 1000,
        mode: 7,
        fontSize: 25,
        rgbColor: 0xFFFFFF,
        content: '["advanced"]',
      ),
    ]);

    final items = parseDanmakuSegProtobuf(payload);
    expect(items.length, 3);
    expect(items[0].id, 100);
    expect(items[0].progressMs, 3200);
    expect(items[0].mode, DanmakuMode.scroll);
    expect(items[0].color, 0xFFFFFFFF);
    expect(items[0].content, '前方高能');

    expect(items[1].id, 300);
    expect(items[1].mode, DanmakuMode.bottom);
    expect(items[1].color, 0xFF00FF00);

    expect(items[2].id, 200);
    expect(items[2].mode, DanmakuMode.top);
    expect(items[2].color, 0xFFFB7299);
    expect(items[2].weight, 9);
  });

  test('parseDanmakuXml parses XML entries and unescapes entities', () {
    const xml = '''
<i>
  <d p="15.5,5,25,16777215,1700000000,0,abc,9002">2 &lt; 3 &amp; &quot;ok&quot;</d>
  <d p="2.25,1,25,16711680,1700000000,0,abc,9001">红字滚动</d>
  <d p="1.0,7,25,16777215,1700000000,0,abc,9003">ignored</d>
</i>
''';
    final items = parseDanmakuXml(xml);
    expect(items.length, 2);
    expect(items[0].id, 9001);
    expect(items[0].progressMs, 2250);
    expect(items[0].color, 0xFFFF0000);
    expect(items[0].content, '红字滚动');

    expect(items[1].id, 9002);
    expect(items[1].progressMs, 15500);
    expect(items[1].mode, DanmakuMode.top);
    expect(items[1].content, '2 < 3 & "ok"');
  });

  test('DanmakuRepository.segmentIndexForMs computes 6-minute segments', () {
    expect(DanmakuRepository.segmentIndexForMs(0), 1);
    expect(DanmakuRepository.segmentIndexForMs(359999), 1);
    expect(DanmakuRepository.segmentIndexForMs(360000), 2);
    expect(DanmakuRepository.segmentIndexForMs(720001), 3);
  });

  testWidgets('TvDanmakuOverlay fetches segment, renders CustomPaint, and stops when disabled', (
    tester,
  ) async {
    final fakeRepo = _FakeDanmakuRepository(const [
      DanmakuItem(
        id: 1,
        progressMs: 100,
        mode: DanmakuMode.scroll,
        fontSize: 25,
        color: 0xFFFFFFFF,
        content: '测试滚动弹幕',
      ),
      DanmakuItem(
        id: 2,
        progressMs: 120,
        mode: DanmakuMode.top,
        fontSize: 25,
        color: 0xFFFB7299,
        content: '测试顶部弹幕',
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [danmakuRepositoryProvider.overrideWithValue(fakeRepo)],
        child: const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 1280,
              height: 720,
              child: TvDanmakuOverlay(
                cid: 123456,
                position: Duration(milliseconds: 50),
                isPlaying: true,
                enabled: true,
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(fakeRepo.fetchCount, 1);
    expect(find.byType(CustomPaint), findsWidgets);

    // Disable danmaku -> shrinks cleanly
    await tester.pumpWidget(
      ProviderScope(
        overrides: [danmakuRepositoryProvider.overrideWithValue(fakeRepo)],
        child: const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 1280,
              height: 720,
              child: TvDanmakuOverlay(
                cid: 123456,
                position: Duration(milliseconds: 200),
                isPlaying: true,
                enabled: false,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(SizedBox), findsWidgets);
  });
}
