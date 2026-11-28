import 'package:bili_tv/core/player/global_player_manager.dart';
import 'package:bili_tv/core/storage/storage_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    GlobalPlayerManager.debugDisableNativeChannel = true;
  });

  tearDownAll(() {
    GlobalPlayerManager.debugDisableNativeChannel = false;
  });

  group('SPEC-011: mountMedia 媒体装载同步状态与防冻结起播测试', () {
    test('mountMedia(autoPlay: true) 后应原子进入播放状态且支持暂停/恢复/停止', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(StorageService(prefs)),
        ],
      );

      final manager = container.read(globalPlayerManagerProvider.notifier);
      expect(manager.hasVideoEngine, isTrue);

      final epoch = await manager.bindOwner('player:BV1historyTest');
      final mounted = await manager.mountMedia(
        ownerId: 'player:BV1historyTest',
        epoch: epoch,
        videoUrl: 'https://example.com/history_video.m4s',
        audioUrl: 'https://example.com/history_audio.m4s',
        autoPlay: true,
      );

      expect(mounted, isTrue);
      expect(container.read(globalPlayerManagerProvider).isPlaying, isTrue);
      expect(container.read(globalPlayerManagerProvider).volume, 100.0);

      await manager.pause();
      expect(container.read(globalPlayerManagerProvider).isPlaying, isFalse);

      await manager.play();
      expect(container.read(globalPlayerManagerProvider).isPlaying, isTrue);

      await manager.stopAudioFor('player:BV1historyTest');
      expect(container.read(globalPlayerManagerProvider).isPlaying, isFalse);

      container.dispose();
    });
  });
}
