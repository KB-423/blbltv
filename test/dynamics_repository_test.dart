import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bili_tv/core/network/api_client.dart';
import 'package:bili_tv/core/storage/storage_service.dart';
import 'package:bili_tv/features/dynamics/data/models/dynamic_feed_model.dart';
import 'package:bili_tv/features/dynamics/data/repositories/dynamics_repository.dart';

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
  late DynamicsRepository repository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'key_wbi_img': 'test_img_key',
      'key_wbi_sub': 'test_sub_key',
      'key_buvid': 'test_buvid',
    });
    final prefs = await SharedPreferences.getInstance();
    apiClient = ApiClient(StorageService(prefs));
    repository = DynamicsRepository(apiClient);
  });

  test(
    'parses following dynamics and keeps real attachment metadata',
    () async {
      apiClient.dio.httpClientAdapter = _MockHttpAdapter((options) async {
        expect(
          options.path.contains('/x/polymer/web-dynamic/v1/feed/all'),
          isTrue,
        );
        expect(options.queryParameters['type'], 'all');
        expect(options.queryParameters['features'], 'itemOpusStyle');

        final body = {
          'code': 0,
          'message': '0',
          'data': {
            'has_more': true,
            'offset': 'next-page-token',
            'items': [
              {
                'id_str': 'dynamic-video-1',
                'type': 'DYNAMIC_TYPE_AV',
                'modules': {
                  'module_author': {
                    'mid': 2233,
                    'name': '测试 UP 主',
                    'face': 'https://example.com/avatar.jpg',
                    'pub_time': '2 小时前',
                    'pub_action': '投稿了视频',
                    'pub_ts': 1764900000,
                    'vip': {'status': 1},
                  },
                  'module_dynamic': {
                    'desc': {'text': '这是一条真实接口结构的视频动态'},
                    'major': {
                      'type': 'MAJOR_TYPE_ARCHIVE',
                      'archive': {
                        'bvid': 'BV1DynamicsTest',
                        'title': '动态视频标题',
                        'cover': 'https://example.com/cover.jpg',
                        'duration_text': '12:34',
                        'stat': {'play': '3.2万', 'danmaku': '128'},
                      },
                    },
                    'topic': {'name': '大屏体验'},
                  },
                  'module_stat': {
                    'comment': {'count': 15},
                    'forward': {'count': '2'},
                    'like': {'count': 1088},
                  },
                },
              },
            ],
          },
        };
        return ResponseBody.fromBytes(
          utf8.encode(jsonEncode(body)),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      final page = await repository.fetchFollowingDynamics();

      expect(page.items, hasLength(1));
      expect(page.offset, 'next-page-token');
      expect(page.hasMore, isTrue);
      final item = page.items.single;
      expect(item.kind, DynamicCardKind.video);
      expect(item.author?.name, '测试 UP 主');
      expect(item.author?.isVip, isTrue);
      expect(item.description, '这是一条真实接口结构的视频动态');
      expect(item.topic, '大屏体验');
      expect(item.video?.bvid, 'BV1DynamicsTest');
      expect(item.video?.playCount, 32000);
      expect(item.video?.durationText, '12:34');
      expect(item.commentCount, 15);
      expect(item.forwardCount, 2);
      expect(item.likeCount, 1088);
    },
  );

  test('surfaces login requirement as a dedicated exception', () async {
    apiClient.dio.httpClientAdapter = _MockHttpAdapter((options) async {
      final body = {'code': -101, 'message': '账号未登录', 'data': null};
      return ResponseBody.fromBytes(
        utf8.encode(jsonEncode(body)),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    });

    await expectLater(
      repository.fetchFollowingDynamics(),
      throwsA(isA<DynamicsLoginRequiredException>()),
    );
  });
}
