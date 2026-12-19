import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 全局 TV 弹幕配置（跨推荐/普通视频/影视番剧播放器共享并持久化）
@immutable
class DanmakuSettings {
  final bool enabled;
  final double fontSizeScale;
  final double speedScale;
  final double displayArea;
  final double opacity;

  const DanmakuSettings({
    this.enabled = true,
    this.fontSizeScale = 1.0,
    this.speedScale = 1.0,
    this.displayArea = 0.75,
    this.opacity = 0.88,
  });

  DanmakuSettings copyWith({
    bool? enabled,
    double? fontSizeScale,
    double? speedScale,
    double? displayArea,
    double? opacity,
  }) {
    return DanmakuSettings(
      enabled: enabled ?? this.enabled,
      fontSizeScale: fontSizeScale ?? this.fontSizeScale,
      speedScale: speedScale ?? this.speedScale,
      displayArea: displayArea ?? this.displayArea,
      opacity: opacity ?? this.opacity,
    );
  }
}

class DanmakuSettingsNotifier extends Notifier<DanmakuSettings> {
  static const _kEnabled = 'tv_danmaku_enabled';
  static const _kFontSize = 'tv_danmaku_font_size';
  static const _kSpeed = 'tv_danmaku_speed';
  static const _kArea = 'tv_danmaku_area';
  static const _kOpacity = 'tv_danmaku_opacity';

  @override
  DanmakuSettings build() {
    Future.microtask(_loadFromPrefs);
    return const DanmakuSettings();
  }

  Future<void> _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!ref.mounted) return;
      state = DanmakuSettings(
        enabled: prefs.getBool(_kEnabled) ?? true,
        fontSizeScale: (prefs.getDouble(_kFontSize) ?? 1.0).clamp(0.7, 1.5),
        speedScale: (prefs.getDouble(_kSpeed) ?? 1.0).clamp(0.6, 1.6),
        displayArea: (prefs.getDouble(_kArea) ?? 0.75).clamp(0.25, 1.0),
        opacity: (prefs.getDouble(_kOpacity) ?? 0.88).clamp(0.3, 1.0),
      );
    } catch (_) {
      // 测试环境无 SharedPreferences 插件时保持默认值
    }
  }

  void toggleEnabled() => setEnabled(!state.enabled);

  void setEnabled(bool enabled) {
    if (state.enabled == enabled) return;
    state = state.copyWith(enabled: enabled);
    _persist((p) => p.setBool(_kEnabled, enabled));
  }

  void setFontSizeScale(double scale) {
    final clamped = scale.clamp(0.7, 1.5);
    state = state.copyWith(fontSizeScale: clamped);
    _persist((p) => p.setDouble(_kFontSize, clamped));
  }

  void setSpeedScale(double speed) {
    final clamped = speed.clamp(0.6, 1.6);
    state = state.copyWith(speedScale: clamped);
    _persist((p) => p.setDouble(_kSpeed, clamped));
  }

  void setDisplayArea(double area) {
    final clamped = area.clamp(0.25, 1.0);
    state = state.copyWith(displayArea: clamped);
    _persist((p) => p.setDouble(_kArea, clamped));
  }

  void setOpacity(double opacity) {
    final clamped = opacity.clamp(0.3, 1.0);
    state = state.copyWith(opacity: clamped);
    _persist((p) => p.setDouble(_kOpacity, clamped));
  }

  Future<void> _persist(Future<bool> Function(SharedPreferences) writer) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await writer(prefs);
    } catch (e) {
      debugPrint('[DanmakuSettings] 持久化弹幕设置失败: $e');
    }
  }
}

final danmakuSettingsProvider =
    NotifierProvider<DanmakuSettingsNotifier, DanmakuSettings>(
      DanmakuSettingsNotifier.new,
    );
