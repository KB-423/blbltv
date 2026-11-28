import 'package:bili_tv/core/player/global_player_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GlobalPlayerManager Single-Kernel & Atomic Track Tests', () {
    test('bindOwner preempts previous owner and blocks stale mountMedia/controls',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final manager = container.read(globalPlayerManagerProvider.notifier);

      // 1. 推荐页绑定内核
      final recEpoch = await manager.bindOwner('recommend');
      expect(manager.isOwner('recommend'), isTrue);
      expect(container.read(globalPlayerManagerProvider).activeOwnerId,
          'recommend');

      // 2. 全屏播放器抢占内核
      final playerEpoch = await manager.bindOwner('player:BV1xx');
      expect(manager.isOwner('recommend'), isFalse);
      expect(manager.isOwner('player:BV1xx'), isTrue);
      expect(playerEpoch, greaterThan(recEpoch));

      // 3. 旧宿主推荐页尝试异步挂入媒体，必须被严格拒绝
      final staleMounted = await manager.mountMedia(
        ownerId: 'recommend',
        epoch: recEpoch,
        videoUrl: 'https://example.com/stale_video.m4s',
        audioUrl: 'https://example.com/stale_audio.m4s',
      );
      expect(staleMounted, isFalse);
      expect(manager.isOwner('player:BV1xx'), isTrue);

      // 4. 旧宿主尝试 unbindOwner，不得误释放当前全屏宿主
      await manager.unbindOwner('recommend');
      expect(manager.isOwner('player:BV1xx'), isTrue);

      // 5. 当前全屏宿主正常 unbindOwner 后，内核恢复空闲态
      await manager.unbindOwner('player:BV1xx');
      expect(container.read(globalPlayerManagerProvider).activeOwnerId, '');
    });

    test(
        'mountMedia enforces atomic video+audio mounting (unpassed track means none)',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final manager = container.read(globalPlayerManagerProvider.notifier);
      final epoch = await manager.bindOwner('player:BVtest');

      // Case 1: 视频 + 音频同时挂入
      final okBoth = await manager.mountMedia(
        ownerId: 'player:BVtest',
        epoch: epoch,
        videoUrl: 'https://example.com/v1.m4s',
        audioUrl: 'https://example.com/a1.m4s',
      );
      expect(okBoth, isTrue);
      expect(manager.debugLastHasVideo, isTrue);
      expect(manager.debugLastHasAudio, isTrue);
      expect(manager.debugLastAudioUrl, 'https://example.com/a1.m4s');

      // Case 2: 只传视频不传音频 (且未声明 embeddedAudio) -> 音频必须被清空为无
      final okVideoOnly = await manager.mountMedia(
        ownerId: 'player:BVtest',
        epoch: epoch,
        videoUrl: 'https://example.com/v2.m4s',
        audioUrl: null,
      );
      expect(okVideoOnly, isTrue);
      expect(manager.debugLastHasVideo, isTrue);
      expect(manager.debugLastHasAudio, isFalse);
      expect(manager.debugLastAudioUrl, '');

      // Case 3: 只传音频不传视频 -> 视频必须清空为无
      final okAudioOnly = await manager.mountMedia(
        ownerId: 'player:BVtest',
        epoch: epoch,
        videoUrl: null,
        audioUrl: 'https://example.com/a3.m4s',
      );
      expect(okAudioOnly, isTrue);
      expect(manager.debugLastHasVideo, isFalse);
      expect(manager.debugLastHasAudio, isTrue);
      expect(manager.debugLastAudioUrl, 'https://example.com/a3.m4s');

      // Case 4: 直播单流混流 (embeddedAudio: true, audioUrl: null) -> 允许内置音轨
      final okLive = await manager.mountMedia(
        ownerId: 'player:BVtest',
        epoch: epoch,
        videoUrl: 'https://example.com/live.m3u8',
        audioUrl: null,
        embeddedAudio: true,
        isLive: true,
      );
      expect(okLive, isTrue);
      expect(manager.debugLastHasVideo, isTrue);
      expect(manager.debugLastHasAudio, isTrue);
      expect(manager.debugLastAudioUrl, '');
    });
  });
}
