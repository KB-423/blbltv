import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/app_constants.dart';

/// 全局本地存储服务
class StorageService {
  final SharedPreferences _prefs;

  StorageService(this._prefs);

  static Future<StorageService> init() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  // Buvid
  String? get buvid => _prefs.getString(AppConstants.keyBuvid);
  Future<bool> setBuvid(String val) =>
      _prefs.setString(AppConstants.keyBuvid, val);

  // Wbi ImgKey / SubKey
  String? get wbiImgKey => _prefs.getString(AppConstants.keyWbiImgKey);
  String? get wbiSubKey => _prefs.getString(AppConstants.keyWbiSubKey);

  Future<void> saveWbiKeys(String imgKey, String subKey) async {
    await _prefs.setString(AppConstants.keyWbiImgKey, imgKey);
    await _prefs.setString(AppConstants.keyWbiSubKey, subKey);
  }

  // 用户偏好画质 (默认 120 为 4K/自动最高，允许 125 HDR / 126 杜比视界，8K 127 降级为 120)
  int get preferredQuality {
    final val = _prefs.getInt('key_preferred_qn') ?? 120;
    if (val > 126) return 120;
    return val;
  }
  Future<bool> setPreferredQuality(int qn) {
    final safeQn = qn > 126 ? 120 : qn;
    return _prefs.setInt('key_preferred_qn', safeQn);
  }

  // 设备 HDR 输出能力开关 (历史留存配置)
  bool get isHdrEnabled => _prefs.getBool('key_enable_hdr') ?? false;
  Future<bool> setHdrEnabled(bool val) =>
      _prefs.setBool('key_enable_hdr', val);

  // 开发者调试：在电脑开发端模拟 HDR 硬件支持 (方便在不支持 HDR 的 PC/模拟器上测试 HDR 片源与画质面板)
  bool get debugSimulateHdrSupport =>
      _prefs.getBool('key_debug_simulate_hdr') ?? false;
  Future<bool> setDebugSimulateHdrSupport(bool val) =>
      _prefs.setBool('key_debug_simulate_hdr', val);

  // 视频播放历史进度 (以 bvid 为 key 保存播放秒数)
  int getVideoProgress(String bvid) =>
      _prefs.getInt('history_pos_$bvid') ?? 0;
  Future<bool> saveVideoProgress(String bvid, int seconds) =>
      _prefs.setInt('history_pos_$bvid', seconds);
  Future<bool> removeVideoProgress(String bvid) =>
      _prefs.remove('history_pos_$bvid');

  // 闪屏预加载元数据缓存
  String? get splashCacheJson => _prefs.getString('key_splash_brand_cache');
  Future<bool> saveSplashCacheJson(String json) =>
      _prefs.setString('key_splash_brand_cache', json);

  // 番剧/影视剧集播放进度 (按 seasonId 保存上次观看的 epId 与播放秒数)
  (int epId, int seconds)? getBangumiProgress(int seasonId) {
    final epId = _prefs.getInt('bangumi_ep_$seasonId');
    final sec = _prefs.getInt('bangumi_pos_$seasonId');
    if (epId == null || epId <= 0) return null;
    return (epId, sec ?? 0);
  }

  Future<void> saveBangumiProgress(
    int seasonId, {
    required int epId,
    required int seconds,
  }) async {
    if (seasonId <= 0 || epId <= 0) return;
    await _prefs.setInt('bangumi_ep_$seasonId', epId);
    await _prefs.setInt('bangumi_pos_$seasonId', seconds < 0 ? 0 : seconds);
  }

  // 通用读写
  String? getString(String key) => _prefs.getString(key);
  Future<bool> setString(String key, String val) => _prefs.setString(key, val);

  bool? getBool(String key) => _prefs.getBool(key);
  Future<bool> setBool(String key, bool val) => _prefs.setBool(key, val);

  Future<bool> remove(String key) => _prefs.remove(key);
  Future<bool> clear() => _prefs.clear();
}

/// Riverpod Provider，在 main.dart 中通过 overrideWithValue 注入初始化完成的实例
final storageServiceProvider = Provider<StorageService>((ref) {
  throw UnimplementedError('StorageService must be initialized in main()');
});
