import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bili_tv/core/network/api_client.dart';
import 'package:bili_tv/core/services/splash_preload_service.dart';
import 'package:bili_tv/core/storage/storage_service.dart';
import 'package:bili_tv/features/splash/presentation/widgets/tv_splash_page.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockSplashAdapter implements HttpClientAdapter {
  int apiCalls = 0;
  int imageDownloads = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.path.contains('/x/v2/splash/brand/list')) {
      apiCalls++;
      final payload = {
        'code': 0,
        'message': 'OK',
        'data': {
          'pull_interval': 1800,
          'preload': <dynamic>[],
          'list': [
            {
              'id': 32,
              'thumb': 'https://i0.hdslb.com/bfs/feed-admin/christmas1.jpg',
              'thumb_hash': 'hash_xmas1',
              'logo_url': 'https://i0.hdslb.com/bfs/archive/logo_white.png',
              'logo_hash': 'hash_logo_w',
              'mode': 'full',
              'thumb_name': '圣诞节1.0',
              'show_logo': true,
            },
            {
              'id': 33,
              'thumb': 'https://i0.hdslb.com/bfs/feed-admin/christmas2.jpg',
              'thumb_hash': 'hash_xmas2',
              'logo_url': 'https://i0.hdslb.com/bfs/archive/logo_white.png',
              'logo_hash': 'hash_logo_w',
              'mode': 'full',
              'thumb_name': '圣诞节2.0',
              'show_logo': true,
            },
            {
              'id': 37,
              'thumb': 'https://i0.hdslb.com/bfs/feed-admin/2233_s3.webp',
              'thumb_hash': 'hash_2233_3',
              'logo_url': 'https://i0.hdslb.com/bfs/archive/logo_pink.png',
              'logo_hash': 'hash_logo_p',
              'mode': 'half',
              'thumb_name': '2233 款式三',
              'show_logo': true,
            },
          ],
        },
      };
      return ResponseBody.fromBytes(
        utf8.encode(jsonEncode(payload)),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }

    imageDownloads++;
    // Minimal 1x1 transparent PNG bytes
    const pngBytes = <int>[
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
      0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
      0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
      0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
      0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
      0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
    ];
    return ResponseBody.fromBytes(pngBytes, 200);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('SplashPreloadService Tests', () {
    test('selectActiveSplash prioritizes server preload, then festival date, then latest 2233', () {
      const items = [
        SplashBrandItem(
          id: 32,
          thumbUrl: 'https://example.com/xmas1.jpg',
          mode: 'full',
          thumbName: '圣诞节1.0',
        ),
        SplashBrandItem(
          id: 33,
          thumbUrl: 'https://example.com/xmas2.jpg',
          mode: 'full',
          thumbName: '圣诞节2.0',
        ),
        SplashBrandItem(
          id: 36,
          thumbUrl: 'https://example.com/2233_4.webp',
          mode: 'half',
          thumbName: '2233 款式四',
        ),
        SplashBrandItem(
          id: 37,
          thumbUrl: 'https://example.com/2233_3.webp',
          mode: 'half',
          thumbName: '2233 款式三',
        ),
      ];

      // 1. Ordinary day -> returns null so bundled crisp HD 2233 + vector pink wordmark is used
      final normal = SplashPreloadService.selectActiveSplash(
        items: items,
        now: DateTime(2026, 4, 15),
      );
      expect(normal, isNull);

      // 2. Christmas (Dec 25) -> selects latest festival splash (圣诞节2.0, id=33)
      final xmas = SplashPreloadService.selectActiveSplash(
        items: items,
        now: DateTime(2026, 12, 25),
      );
      expect(xmas?.id, 33);
      expect(xmas?.isFullScreen, isTrue);

      // 3. Server preload window active -> overrides everything
      final now = DateTime(2026, 4, 15, 12);
      final preload = [
        SplashBrandItem(
          id: 99,
          thumbUrl: 'https://example.com/spring_event.webp',
          mode: 'full',
          thumbName: '春季限定',
          beginTime: now.subtract(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
          endTime: now.add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
        ),
      ];
      final activePreload = SplashPreloadService.selectActiveSplash(
        items: items,
        preload: preload,
        now: now,
      );
      expect(activePreload?.id, 99);
    });

    test('refreshAndPreload downloads assets to disk, persists metadata, and respects pullInterval', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = StorageService(prefs);
      final apiClient = ApiClient(storage);
      final adapter = _MockSplashAdapter();
      apiClient.dio.httpClientAdapter = adapter;

      final tempDir = await Directory.systemTemp.createTemp('bili_tv_splash_test_');
      addTearDown(() async {
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      });

      final service = SplashPreloadService(
        apiClient,
        storage,
        cacheDirProvider: () async => tempDir,
      );

      final xmasDay = DateTime(2026, 12, 25, 10, 0);
      final result = await service.refreshAndPreload(now: xmasDay);
      expect(result, isNotNull);
      expect(result!.id, 33);
      expect(result.isFullScreen, isTrue);
      expect(File(result.thumbFilePath).existsSync(), isTrue);
      expect(result.hasValidLogoFile, isTrue);
      expect(adapter.apiCalls, 1);
      expect(adapter.imageDownloads, 2);

      // Subsequent call within pull_interval (1800s) is served from cache without hitting API.
      final cached = await service.refreshAndPreload(
        now: xmasDay.add(const Duration(minutes: 5)),
      );
      expect(cached?.id, 33);
      expect(adapter.apiCalls, 1);

      // Cold-start synchronous loader returns valid cached config immediately.
      final loaded = SplashPreloadService.loadValidCached(storage, now: xmasDay);
      expect(loaded?.id, 33);
      expect(loaded?.thumbFilePath, result.thumbFilePath);
    });

    testWidgets('TvSplashPage renders bundled default splash cleanly without preloaded config', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: TvSplashPage(reduceMotion: true),
        ),
      );
      await tester.pump();
      expect(find.bySemanticsLabel('哔哩哔哩 22 娘和 33 娘'), findsOneWidget);
      expect(find.bySemanticsLabel('bilibili'), findsOneWidget);
    });
  });
}
