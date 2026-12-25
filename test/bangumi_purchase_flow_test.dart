import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bili_tv/core/network/api_client.dart';
import 'package:bili_tv/core/storage/storage_service.dart';
import 'package:bili_tv/core/tv_focus/tv_focus.dart';
import 'package:bili_tv/features/bangumi/data/models/bangumi_episode_model.dart';
import 'package:bili_tv/features/bangumi/data/models/bangumi_pay_info.dart';
import 'package:bili_tv/features/bangumi/data/repositories/bangumi_repository.dart';
import 'package:bili_tv/features/bangumi/presentation/providers/bangumi_player_provider.dart';
import 'package:bili_tv/features/bangumi/presentation/providers/bangumi_player_state.dart';
import 'package:bili_tv/features/bangumi/presentation/screens/tv_bangumi_player_screen.dart';
import 'package:bili_tv/features/bangumi/presentation/widgets/tv_bangumi_purchase_dialog.dart';
import 'package:bili_tv/features/player/data/repositories/player_repository.dart';
import 'package:bili_tv/features/user/presentation/providers/auth_provider.dart';
import 'package:bili_tv/features/user/presentation/providers/auth_state.dart';
import 'package:bili_tv/models/video/play_url_model.dart';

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

ResponseBody _jsonResponse(Map<String, dynamic> body) {
  return ResponseBody.fromBytes(
    utf8.encode(jsonEncode(body)),
    200,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

class _StaticAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(isCheckingLogin: false);
}

class _FakeBangumiRepository extends BangumiRepository {
  BangumiPayInfo? userStatus;
  int userStatusCalls = 0;

  _FakeBangumiRepository(super.apiClient, {this.userStatus});

  @override
  Future<
    ({
      String seasonTitle,
      List<BangumiEpisodeModel> episodes,
      bool isTrailerOnly,
      String pubTimeShow,
      BangumiPayInfo? payInfo,
    })
  >
  fetchSeasonPlayableContent(int seasonId) async {
    return (
      seasonTitle: '蜘蛛侠：纵横宇宙',
      episodes: const [
        BangumiEpisodeModel(
          id: 568671,
          bvid: 'BVspider1',
          cid: 717403757,
          title: '正片',
          shareUrl: 'https://www.bilibili.com/bangumi/play/ep568671',
        ),
      ],
      isTrailerOnly: false,
      pubTimeShow: '',
      payInfo: const BangumiPayInfo(
        price: '6.0',
        vipPrice: '3',
        purchaseUrl: 'https://www.bilibili.com/bangumi/play/ss41742',
      ),
    );
  }

  @override
  Future<BangumiPayInfo?> fetchSeasonUserStatus(int seasonId) async {
    userStatusCalls++;
    return userStatus;
  }
}

class _FakePlayerRepository extends PlayerRepository {
  bool isPreview;
  int fetchPlayUrlCalls = 0;

  _FakePlayerRepository(super.apiClient, {this.isPreview = true});

  @override
  Future<VideoPlayInfo> fetchPlayUrl({
    required String bvid,
    required int cid,
    int? epId,
    bool isBangumi = false,
    int qn = 120,
  }) async {
    fetchPlayUrlCalls++;
    return VideoPlayInfo(
      bvid: bvid,
      cid: cid,
      playUrl: isPreview
          ? 'https://example.com/preview.mp4'
          : 'https://example.com/full.m4s',
      currentQn: 80,
      isPreview: isPreview,
      previewStatus: isPreview ? 8 : 2,
      qualities: const [VideoQualityItem(qn: 80, desc: '1080P 高清')],
    );
  }

  @override
  Future<void> reportHeartbeat({
    required String bvid,
    required int cid,
    required int playedTime,
    int duration = 0,
    int type = 3,
    int subType = 0,
    int? epid,
    int? sid,
  }) async {}
}

class _FakePreviewBangumiPlayerNotifier extends BangumiPlayerNotifier {
  _FakePreviewBangumiPlayerNotifier(super.seasonId);

  @override
  BangumiPlayerState build() {
    return const BangumiPlayerState(
      seasonId: 41742,
      seasonTitle: '蜘蛛侠：纵横宇宙',
      currentEpIndex: 0,
      isLoading: false,
      isPlaying: true,
      showControls: false,
      isPreview: true,
      duration: Duration(minutes: 6),
      position: Duration(minutes: 1),
      currentQn: 80,
      qualities: [VideoQualityItem(qn: 80, desc: '1080P 高清')],
      episodes: [
        BangumiEpisodeModel(
          id: 568671,
          bvid: 'BVspider1',
          cid: 717403757,
          title: '原版',
          shareUrl: 'https://www.bilibili.com/bangumi/play/ep568671',
        ),
      ],
      payInfo: BangumiPayInfo(
        price: '6.0',
        vipPrice: '3',
        realPrice: '6',
        dialogTitle: '应版权方要求本片需付费购买，大会员享特价',
        dialogDesc: '购买后可在48小时内观看',
        leftButtonTitle: '6B币购买',
        rightButtonTitle: '大会员3B币购买',
        purchaseUrl: 'https://www.bilibili.com/bangumi/play/ep568671',
      ),
    );
  }

  @override
  void openPurchaseDialog({bool triggeredByPreviewEnd = false}) {
    state = state.copyWith(
      showPurchaseDialog: true,
      showControls: false,
      purchaseStatusMessage: triggeredByPreviewEnd
          ? '试看已结束，使用手机哔哩哔哩扫码购买后将自动从当前进度续播'
          : '使用手机哔哩哔哩扫码前往官方页面购买，支付完成后将自动解锁完整正片',
    );
  }

  @override
  void closePurchaseDialog() {
    state = state.copyWith(
      showPurchaseDialog: false,
      isCheckingPurchase: false,
      purchaseStatusMessage: null,
    );
  }

  @override
  Future<bool> checkPurchaseAndResume() async {
    state = state.copyWith(
      isCheckingPurchase: false,
      purchaseStatusMessage: '暂未检测到购买生效，请确认手机端已完成支付后重试',
    );
    return false;
  }

  @override
  void hideControls() {
    state = state.copyWith(showControls: false);
  }

  @override
  void pauseAndStopAudio() {}

  @override
  void disposePlayer() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late StorageService storageService;
  late ApiClient apiClient;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'key_wbi_img': 'test_img_key',
      'key_wbi_sub': 'test_sub_key',
      'key_buvid': 'test_buvid',
    });
    final prefs = await SharedPreferences.getInstance();
    storageService = StorageService(prefs);
    apiClient = ApiClient(storageService);
  });

  group('BangumiPayInfo', () {
    test('parses single-purchase movie ss41742 season detail and user status', () {
      final detailInfo = BangumiPayInfo.fromSeasonDetail({
        'payment': {'price': '6.0', 'vip_price': '3', 'promotion': '成为大会员可半价观看本片！'},
        'user_status': {'pay': 0, 'pay_pack_paid': 0},
        'share_url': 'https://www.bilibili.com/bangumi/play/ss41742',
      }, seasonId: 41742);

      expect(detailInfo.requiresSinglePurchase, isTrue);
      expect(detailInfo.isEntitled, isFalse);
      expect(detailInfo.priceSummary, '6 B币 · 大会员 3 B币');
      expect(detailInfo.actionLabel, '扫码购买正片');

      final liveStatus = BangumiPayInfo.fromUserStatus({
        'pay': 0,
        'pay_pack_paid': 0,
        'real_price': '6',
        'dialog': {
          'title': '应版权方要求本片需付费购买，大会员享特价',
          'desc': '购买后可在48小时内观看',
          'btn_left': {'title': '6B币购买', 'type': 'pay'},
          'btn_right': {'title': '大会员3B币购买', 'type': 'vip'},
        },
      }, seasonId: 41742);

      final merged = detailInfo.mergeUserStatus(liveStatus);
      expect(merged.dialogTitle, '应版权方要求本片需付费购买，大会员享特价');
      expect(merged.dialogDesc, '购买后可在48小时内观看');
      expect(merged.realPrice, '6');
      expect(merged.isEntitled, isFalse);

      final paid = merged.mergeUserStatus(
        BangumiPayInfo.fromUserStatus({'pay': 1}, seasonId: 41742),
      );
      expect(paid.isPaid, isTrue);
      expect(paid.isEntitled, isTrue);
    });

    test('parses VIP-only movie ss41937 correctly', () {
      final info = BangumiPayInfo.fromSeasonDetail({
        'payment': {'price': '0.0', 'vip_price': '0', 'tip': '大会员专享观看特权哦~'},
        'user_status': {'pay': 0, 'pay_pack_paid': 0},
        'share_url': 'https://www.bilibili.com/bangumi/play/ss41937',
      }, seasonId: 41937);

      expect(info.requiresSinglePurchase, isFalse);
      expect(info.isEntitled, isFalse);
      expect(info.priceSummary, '大会员专享');
      expect(info.actionLabel, '扫码开通解锁');

      final vipUser = info.mergeUserStatus(
        BangumiPayInfo.fromUserStatus({
          'pay': 0,
          'vip_info': {'status': 1},
        }, seasonId: 41937),
      );
      expect(vipUser.isEntitled, isTrue);
    });
  });

  group('PlayerRepository is_preview parsing', () {
    test('parses is_preview=1 and status=8 from pgc playurl', () async {
      apiClient.dio.httpClientAdapter = _MockHttpAdapter((options) async {
        expect(options.path, contains('/pgc/player/web/playurl'));
        return _jsonResponse({
          'code': 0,
          'message': 'success',
          'result': {
            'quality': 32,
            'is_preview': 1,
            'status': 8,
            'accept_quality': [32],
            'accept_description': ['480P 清晰'],
            'durl': [
              {'url': 'https://example.com/preview_6min.mp4'},
            ],
          },
        });
      });

      final repo = PlayerRepository(apiClient);
      final playInfo = await repo.fetchPlayUrl(
        bvid: 'BVfv4y1K7xA',
        cid: 717403757,
        epId: 568671,
        isBangumi: true,
        qn: 80,
      );
      expect(playInfo.isPreview, isTrue);
      expect(playInfo.previewStatus, 8);
    });
  });

  group('BangumiPlayerNotifier purchase polling & unlock', () {
    test('preview completion opens dialog, unpaid check stays open, paid poll unlocks full stream', () async {
      final fakeBangumiRepo = _FakeBangumiRepository(
        apiClient,
        userStatus: const BangumiPayInfo(
          isPaid: false,
          realPrice: '6',
          dialogTitle: '应版权方要求本片需付费购买',
          dialogDesc: '购买后可在48小时内观看',
        ),
      );
      final fakePlayerRepo = _FakePlayerRepository(apiClient, isPreview: true);

      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(storageService),
          bangumiRepositoryProvider.overrideWithValue(fakeBangumiRepo),
          playerRepositoryProvider.overrideWithValue(fakePlayerRepo),
        ],
      );
      addTearDown(container.dispose);

      final sub = container.listen(bangumiPlayerProvider(41742), (_, _) {});
      addTearDown(sub.close);
      final notifier = container.read(bangumiPlayerProvider(41742).notifier);

      // Wait for initial season load & preview playurl fetch
      await Future<void>.delayed(const Duration(milliseconds: 50));
      var state = container.read(bangumiPlayerProvider(41742));
      expect(state.isPreview, isTrue);
      expect(state.showPurchaseDialog, isFalse);

      // Simulate 6-minute preview completing
      notifier.handlePlaybackCompletedForTest();
      state = container.read(bangumiPlayerProvider(41742));
      expect(state.showPurchaseDialog, isTrue);

      // Manual check while still unpaid stays open with feedback
      final unpaidResult = await notifier.checkPurchaseAndResume();
      expect(unpaidResult, isFalse);
      state = container.read(bangumiPlayerProvider(41742));
      expect(state.showPurchaseDialog, isTrue);
      expect(state.purchaseStatusMessage, contains('暂未检测到购买生效'));

      // Simulate user finishing payment on phone -> poll detects pay=1 & unlocks
      fakeBangumiRepo.userStatus = const BangumiPayInfo(isPaid: true);
      fakePlayerRepo.isPreview = false;
      await notifier.pollPurchaseStatusOnce();

      state = container.read(bangumiPlayerProvider(41742));
      expect(state.isPreview, isFalse);
      expect(state.showPurchaseDialog, isFalse);
      expect(state.currentPlayUrl, 'https://example.com/full.m4s');

      notifier.disposePlayer();
    });
  });

  group('TvBangumiPlayerScreen & TvBangumiPurchaseDialog UI', () {
    testWidgets('shows preview banner, purchase pill, and opens/closes QR modal route', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final fakeNotifier = _FakePreviewBangumiPlayerNotifier(41742);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            authProvider.overrideWith(_StaticAuthNotifier.new),
            bangumiPlayerProvider(41742).overrideWith(() => fakeNotifier),
          ],
          child: MaterialApp(
            builder: TvFocusRoot.wrap(),
            home: const TvBangumiPlayerScreen(seasonId: 41742),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));

      // 1. 试看态静默提示条可见
      expect(find.textContaining('试看前 6 分钟'), findsOneWidget);

      // 2. 呼出控制浮层，显示「扫码购买正片」入口按钮与试看徽标
      await tester.sendKeyDownEvent(LogicalKeyboardKey.contextMenu);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.contextMenu);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(find.textContaining('试看中 · 试看前 6 分钟 · 6 B币 · 大会员 3 B币'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is TvFocusable && w.stableKey == 'ugc.act.purchase',
        ),
        findsOneWidget,
      );

      // 3. 打开扫码购买弹窗（TvModalOverlayRoute）
      fakeNotifier.openPurchaseDialog(triggeredByPreviewEnd: true);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(TvBangumiPurchaseDialog), findsOneWidget);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.text('6 B币 · 大会员 3 B币'), findsOneWidget);
      expect(find.text('我已购买，立即刷新'), findsOneWidget);
      expect(find.text('购买后可在48小时内观看'), findsOneWidget);

      // 4. 点击刷新按钮（模拟未支付），弹窗保持打开并更新状态文案
      await tester.tap(find.text('我已购买，立即刷新'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(TvBangumiPurchaseDialog), findsOneWidget);
      expect(find.textContaining('暂未检测到购买生效'), findsOneWidget);

      // 5. 按返回键关闭弹窗并重置 showPurchaseDialog
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(TvBangumiPurchaseDialog), findsNothing);
      expect(fakeNotifier.state.showPurchaseDialog, isFalse);
    });
  });
}
