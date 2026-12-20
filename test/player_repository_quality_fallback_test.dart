import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bili_tv/core/network/api_client.dart';
import 'package:bili_tv/core/services/codec_capability_service.dart';
import 'package:bili_tv/core/storage/storage_service.dart';
import 'package:bili_tv/features/player/data/repositories/player_repository.dart';

class _MockHttpAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;
  _MockHttpAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ApiClient apiClient;
  late PlayerRepository repository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'key_wbi_img': 'test_img_key',
      'key_wbi_sub': 'test_sub_key',
      'key_buvid': 'test_buvid',
    });
    final prefs = await SharedPreferences.getInstance();
    apiClient = ApiClient(StorageService(prefs));
    repository = PlayerRepository(
      apiClient,
      codecCapability: const DeviceCodecCapability(
        maxOverallWidth: 3840,
        maxOverallHeight: 2160,
        maxOverallFps: 60,
        supports4k: true,
        supports8k: false,
        supports4k60: true,
        supports4k120: false,
      ),
    );
  });

  test(
    'Requesting 4K (120) on a 1080P-max video selects 1080P (80) instead of 480P (32) with non-128 width',
    () async {
      apiClient.dio.httpClientAdapter = _MockHttpAdapter((options) async {
        final payload = {
          'code': 0,
          'data': {
            'quality': 80,
            'accept_quality': [80, 64, 32, 16],
            'accept_description': ['1080P 高清', '720P 高清', '480P 清晰', '360P 流畅'],
            'dash': {
              'video': [
                {
                  'id': 80,
                  'codecid': 12,
                  'codecs': 'hev1.1.6.L120.90',
                  'width': 1920,
                  'height': 1080,
                  'frameRate': '30.000',
                  'bandwidth': 4200000,
                  'baseUrl': 'https://upos-sz-mirrorcos.bilivideo.com/v_1080_hevc.m4s',
                },
                {
                  'id': 64,
                  'codecid': 12,
                  'codecs': 'hev1.1.6.L93.90',
                  'width': 1280,
                  'height': 720,
                  'frameRate': '30.000',
                  'bandwidth': 2000000,
                  'baseUrl': 'https://upos-sz-mirrorcos.bilivideo.com/v_720_hevc.m4s',
                },
                // 852x480 非 128 对齐在旧逻辑下 AVC 得分 400 > 1080P HEVC 300，会错误选中 480P
                {
                  'id': 32,
                  'codecid': 7,
                  'codecs': 'avc1.64001F',
                  'width': 852,
                  'height': 480,
                  'frameRate': '30.000',
                  'bandwidth': 900000,
                  'baseUrl': 'https://upos-sz-mirrorcos.bilivideo.com/v_480_avc.m4s',
                },
              ],
              'audio': [
                {
                  'id': 30280,
                  'baseUrl': 'https://upos-sz-mirrorcos.bilivideo.com/a_192k.m4s',
                },
              ],
            },
          },
        };
        return ResponseBody.fromString(
          jsonEncode(payload),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      final info = await repository.fetchPlayUrl(
        bvid: 'BVtest4kfallback',
        cid: 12345,
        qn: 120,
      );

      expect(info.currentQn, 80);
      expect(info.width, 1920);
      expect(info.height, 1080);
      expect(info.playUrl, contains('v_1080_hevc.m4s'));
    },
  );

  test('Requesting 4K (120) selects 4K (120) when available', () async {
    apiClient.dio.httpClientAdapter = _MockHttpAdapter((options) async {
      final payload = {
        'code': 0,
        'data': {
          'quality': 120,
          'accept_quality': [120, 80, 32],
          'accept_description': ['4K 超清', '1080P 高清', '480P 清晰'],
          'dash': {
            'video': [
              {
                'id': 120,
                'codecid': 12,
                'codecs': 'hev1.1.6.L150.90',
                'width': 3840,
                'height': 2160,
                'frameRate': '60.000',
                'bandwidth': 16000000,
                'baseUrl': 'https://upos-sz-mirrorcos.bilivideo.com/v_4k_hevc.m4s',
              },
              {
                'id': 32,
                'codecid': 7,
                'codecs': 'avc1.64001F',
                'width': 852,
                'height': 480,
                'frameRate': '30.000',
                'bandwidth': 900000,
                'baseUrl': 'https://upos-sz-mirrorcos.bilivideo.com/v_480_avc.m4s',
              },
            ],
            'audio': [
              {
                'id': 30280,
                'baseUrl': 'https://upos-sz-mirrorcos.bilivideo.com/a_192k.m4s',
              },
            ],
          },
        },
      };
      return ResponseBody.fromString(
        jsonEncode(payload),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    });

    final info = await repository.fetchPlayUrl(
      bvid: 'BVtest4kexact',
      cid: 67890,
      qn: 120,
    );

    expect(info.currentQn, 120);
    expect(info.width, 3840);
    expect(info.height, 2160);
    expect(info.playUrl, contains('v_4k_hevc.m4s'));

    final q4k = info.qualities.firstWhere((q) => q.qn == 120);
    expect(q4k.frameRate, 60);
    expect(q4k.displayLabel, '4K 超清 · 60fps');
    expect(q4k.statusBadge, isNull);
    expect(q4k.isPlayable, isTrue);

    final q1080 = info.qualities.firstWhere((q) => q.qn == 80);
    expect(q1080.isStreamAvailable, isFalse);
    expect(q1080.statusBadge, '需登录');
  });

  test('Quality items expose fps, hardware-unsupported badge for 4K 120fps, and VIP badge for undelivered 4K', () async {
    apiClient.dio.httpClientAdapter = _MockHttpAdapter((options) async {
      final payload = {
        'code': 0,
        'data': {
          'quality': 116,
          'accept_quality': [127, 120, 116, 80],
          'accept_description': ['超高清 8K', '超清 4K', '高清 1080P60', '高清 1080P'],
          'dash': {
            'video': [
              {
                'id': 120,
                'codecid': 12,
                'codecs': 'hev1.1.6.L153.90',
                'width': 3840,
                'height': 2160,
                'frameRate': '120.000',
                'bandwidth': 24000000,
                'baseUrl': 'https://upos-sz-mirrorcos.bilivideo.com/v_4k120.m4s',
              },
              {
                'id': 116,
                'codecid': 12,
                'codecs': 'hev1.1.6.L123.90',
                'width': 1920,
                'height': 1080,
                'frameRate': '60.000',
                'bandwidth': 6000000,
                'baseUrl': 'https://upos-sz-mirrorcos.bilivideo.com/v_1080p60.m4s',
              },
              {
                'id': 80,
                'codecid': 12,
                'codecs': 'hev1.1.6.L120.90',
                'width': 1920,
                'height': 1080,
                'frameRate': '30.000',
                'bandwidth': 3500000,
                'baseUrl': 'https://upos-sz-mirrorcos.bilivideo.com/v_1080p30.m4s',
              },
            ],
            'audio': [
              {
                'id': 30280,
                'baseUrl': 'https://upos-sz-mirrorcos.bilivideo.com/a_192k.m4s',
              },
            ],
          },
        },
      };
      return ResponseBody.fromString(
        jsonEncode(payload),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    });

    final info = await repository.fetchPlayUrl(
      bvid: 'BV1eSs26QEXp',
      cid: 43709564693,
      qn: 120,
    );

    // 4K 120fps 超出 4K60 硬件上限时应安全回退至 1080P60 (116)
    expect(info.currentQn, 116);
    final q8k = info.qualities.firstWhere((q) => q.qn == 127);
    expect(q8k.statusBadge, '硬件不支持');

    final q4k = info.qualities.firstWhere((q) => q.qn == 120);
    expect(q4k.frameRate, 120);
    expect(q4k.displayLabel, '超清 4K · 120fps');
    expect(q4k.statusBadge, '硬件不支持');

    final q1080p60 = info.qualities.firstWhere((q) => q.qn == 116);
    expect(q1080p60.frameRate, 60);
    expect(q1080p60.displayLabel, '高清 1080P · 60fps');
    expect(q1080p60.statusBadge, isNull);

    final q1080p30 = info.qualities.firstWhere((q) => q.qn == 80);
    expect(q1080p30.frameRate, 30);
    expect(q1080p30.displayLabel, '高清 1080P · 30fps');
    expect(q1080p30.statusBadge, isNull);
  });
}
