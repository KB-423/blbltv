import 'dart:io';

import 'package:bili_tv/core/player/global_player_manager.dart';
import 'package:bili_tv/core/storage/storage_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    MediaKit.ensureInitialized();
    GlobalPlayerManager.debugDisableVideoController = true;
  });

  tearDownAll(() {
    GlobalPlayerManager.debugDisableVideoController = false;
  });

  group('SPEC-011: mountMedia 媒体装载同步状态与防冻结起播测试', () {
    test('mountMedia(autoPlay: true) 在 open(play: false) 后必须实际触发 p.play() 解除暂停',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(StorageService(prefs)),
        ],
      );

      final manager = container.read(globalPlayerManagerProvider.notifier);
      final player = manager.player;
      expect(player, isNotNull);

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) {
        req.response.statusCode = HttpStatus.notFound;
        req.response.close();
      });
      try {
        final baseUrl = 'http://127.0.0.1:${server.port}';
        final epoch = await manager.bindOwner('player:BV1historyTest');
        final mounted = await manager.mountMedia(
          ownerId: 'player:BV1historyTest',
          epoch: epoch,
          videoUrl: '$baseUrl/history_video.m4s',
          audioUrl: '$baseUrl/history_audio.m4s',
          autoPlay: true,
        );

        expect(mounted, isTrue);
        // 关键断言：即便 open(..., play: false) 会短暂清空 media_kit 的 playlist 缓存，
        // mountMedia(autoPlay: true) 仍须真实调用 p.play() 使底层状态进入 playing = true
        expect(player!.state.playing, isTrue);
        expect(container.read(globalPlayerManagerProvider).isPlaying, isTrue);

        // 立即暂停 / 再起播 / 停止均应真实透传至底层 Player
        await manager.pause();
        expect(player.state.playing, isFalse);
        expect(container.read(globalPlayerManagerProvider).isPlaying, isFalse);

        await manager.play();
        expect(player.state.playing, isTrue);
        expect(container.read(globalPlayerManagerProvider).isPlaying, isTrue);

        await manager.stop();
        expect(player.state.playing, isFalse);
        expect(container.read(globalPlayerManagerProvider).isPlaying, isFalse);
      } finally {
        await server.close(force: true);
        await manager.stopAndDisposeForExit();
        container.dispose();
      }
    });

    test('未装载有效媒体流时，play/pause/seekTo/stop/setRate 仍保持安全空保护', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(StorageService(prefs)),
        ],
      );

      final manager = container.read(globalPlayerManagerProvider.notifier);
      final player = manager.player!;

      try {
        final epoch = await manager.bindOwner('player:BVEmpty');
        final mounted = await manager.mountMedia(
          ownerId: 'player:BVEmpty',
          epoch: epoch,
          videoUrl: '',
          autoPlay: true,
        );
        expect(mounted, isTrue);
        expect(player.state.playing, isFalse);

        await manager.play();
        expect(container.read(globalPlayerManagerProvider).isPlaying, isTrue);
        expect(player.state.playing, isFalse);

        await manager.pause();
        expect(container.read(globalPlayerManagerProvider).isPlaying, isFalse);
        await manager.seekTo(const Duration(seconds: 5));
        await manager.setRate(1.5);
        await manager.stop();
      } finally {
        await manager.stopAndDisposeForExit();
        container.dispose();
      }
    });
  });
}
