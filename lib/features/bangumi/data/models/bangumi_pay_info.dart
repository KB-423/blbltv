import 'package:flutter/foundation.dart';

/// PGC（电影/番剧/纪录片等）付费与权益信息。
///
/// 数据来源：
/// - `/pgc/view/web/season`（`payment`、`user_status`、`share_url`、`link`）
/// - `/pgc/view/web/season/user/status`（实时 `pay`、`pay_pack_paid`、`real_price`、`vip_info`、`dialog`）
@immutable
class BangumiPayInfo {
  final bool isPaid;
  final bool isVip;
  final String price;
  final String vipPrice;
  final String realPrice;
  final String promotion;
  final String dialogTitle;
  final String dialogDesc;
  final String leftButtonTitle;
  final String rightButtonTitle;
  final String purchaseUrl;

  const BangumiPayInfo({
    this.isPaid = false,
    this.isVip = false,
    this.price = '',
    this.vipPrice = '',
    this.realPrice = '',
    this.promotion = '',
    this.dialogTitle = '',
    this.dialogDesc = '',
    this.leftButtonTitle = '',
    this.rightButtonTitle = '',
    this.purchaseUrl = '',
  });

  static double _parsePositivePrice(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 0;
    return double.tryParse(trimmed) ?? 0;
  }

  static String _formatPriceNumber(String raw) {
    final trimmed = raw.trim();
    final parsed = double.tryParse(trimmed);
    if (parsed == null) return trimmed;
    if (parsed == parsed.roundToDouble()) {
      return parsed.toInt().toString();
    }
    return parsed.toString();
  }

  /// 是否属于单点付费/打包购买影片（而非仅大会员专享）。
  bool get requiresSinglePurchase {
    if (_parsePositivePrice(price) > 0) return true;
    if (_parsePositivePrice(realPrice) > 0) return true;
    return leftButtonTitle.contains('购买') || rightButtonTitle.contains('购买');
  }

  /// 当前账号是否已具备完整播放权益。
  bool get isEntitled => isPaid || (!requiresSinglePurchase && isVip);

  /// 简洁价格摘要文案。
  String get priceSummary {
    final hasPrice = _parsePositivePrice(price) > 0;
    final hasVipPrice = _parsePositivePrice(vipPrice) > 0;
    final hasRealPrice = _parsePositivePrice(realPrice) > 0;

    if (hasPrice && hasVipPrice && _formatPriceNumber(price) != _formatPriceNumber(vipPrice)) {
      return '${_formatPriceNumber(price)} B币 · 大会员 ${_formatPriceNumber(vipPrice)} B币';
    }
    if (hasRealPrice) {
      return '${_formatPriceNumber(realPrice)} B币';
    }
    if (hasPrice) {
      return '${_formatPriceNumber(price)} B币';
    }
    if (hasVipPrice) {
      return '大会员 ${_formatPriceNumber(vipPrice)} B币';
    }
    return '大会员专享';
  }

  /// 播放器控制栏中的购买/解锁按钮文案。
  String get actionLabel => requiresSinglePurchase ? '扫码购买正片' : '扫码开通解锁';

  BangumiPayInfo copyWith({
    bool? isPaid,
    bool? isVip,
    String? price,
    String? vipPrice,
    String? realPrice,
    String? promotion,
    String? dialogTitle,
    String? dialogDesc,
    String? leftButtonTitle,
    String? rightButtonTitle,
    String? purchaseUrl,
  }) {
    return BangumiPayInfo(
      isPaid: isPaid ?? this.isPaid,
      isVip: isVip ?? this.isVip,
      price: price ?? this.price,
      vipPrice: vipPrice ?? this.vipPrice,
      realPrice: realPrice ?? this.realPrice,
      promotion: promotion ?? this.promotion,
      dialogTitle: dialogTitle ?? this.dialogTitle,
      dialogDesc: dialogDesc ?? this.dialogDesc,
      leftButtonTitle: leftButtonTitle ?? this.leftButtonTitle,
      rightButtonTitle: rightButtonTitle ?? this.rightButtonTitle,
      purchaseUrl: purchaseUrl ?? this.purchaseUrl,
    );
  }

  /// 合并 `/pgc/view/web/season/user/status` 返回的实时权益与弹窗文案。
  BangumiPayInfo mergeUserStatus(BangumiPayInfo liveStatus) {
    String pick(String live, String fallback) =>
        live.trim().isNotEmpty ? live.trim() : fallback;

    return BangumiPayInfo(
      isPaid: liveStatus.isPaid || isPaid,
      isVip: liveStatus.isVip || isVip,
      price: pick(liveStatus.price, price),
      vipPrice: pick(liveStatus.vipPrice, vipPrice),
      realPrice: pick(liveStatus.realPrice, realPrice),
      promotion: pick(liveStatus.promotion, promotion),
      dialogTitle: pick(liveStatus.dialogTitle, dialogTitle),
      dialogDesc: pick(liveStatus.dialogDesc, dialogDesc),
      leftButtonTitle: pick(liveStatus.leftButtonTitle, leftButtonTitle),
      rightButtonTitle: pick(liveStatus.rightButtonTitle, rightButtonTitle),
      purchaseUrl: pick(liveStatus.purchaseUrl, purchaseUrl),
    );
  }

  static String _fallbackUrl(int seasonId) =>
      seasonId > 0 ? 'https://www.bilibili.com/bangumi/play/ss$seasonId' : '';

  static String _firstNonEmpty(Iterable<dynamic> candidates) {
    for (final c in candidates) {
      final str = c?.toString().trim() ?? '';
      if (str.isNotEmpty) return str;
    }
    return '';
  }

  factory BangumiPayInfo.fromSeasonDetail(
    Map<String, dynamic> detail, {
    required int seasonId,
  }) {
    final payment = detail['payment'];
    final paymentMap = payment is Map
        ? Map<String, dynamic>.from(payment)
        : const <String, dynamic>{};
    final userStatus = detail['user_status'];
    final userStatusMap = userStatus is Map
        ? Map<String, dynamic>.from(userStatus)
        : const <String, dynamic>{};

    final pay = (userStatusMap['pay'] as num?)?.toInt() ?? 0;
    final payPackPaid = (userStatusMap['pay_pack_paid'] as num?)?.toInt() ?? 0;
    final vipInfo = userStatusMap['vip_info'];
    final vipStatus = vipInfo is Map
        ? ((vipInfo['status'] as num?)?.toInt() ?? 0)
        : 0;

    final purchaseUrl = _firstNonEmpty([
      detail['share_url'],
      detail['link'],
      _fallbackUrl(seasonId),
    ]);

    return BangumiPayInfo(
      isPaid: pay == 1 || payPackPaid == 1,
      isVip: vipStatus == 1,
      price: paymentMap['price']?.toString().trim() ?? '',
      vipPrice: paymentMap['vip_price']?.toString().trim() ?? '',
      promotion: _firstNonEmpty([
        paymentMap['promotion'],
        paymentMap['vip_promotion'],
        paymentMap['vip_first_promotion'],
      ]),
      dialogTitle: paymentMap['tip']?.toString().trim() ?? '',
      purchaseUrl: purchaseUrl,
    );
  }

  factory BangumiPayInfo.fromUserStatus(
    Map<String, dynamic> result, {
    required int seasonId,
  }) {
    final pay = (result['pay'] as num?)?.toInt() ?? 0;
    final payPackPaid = (result['pay_pack_paid'] as num?)?.toInt() ?? 0;
    final vipInfo = result['vip_info'];
    final vipStatus = vipInfo is Map
        ? ((vipInfo['status'] as num?)?.toInt() ?? 0)
        : 0;

    final dialog = result['dialog'];
    final dialogMap = dialog is Map
        ? Map<String, dynamic>.from(dialog)
        : const <String, dynamic>{};
    final newDesc = dialogMap['new_desc'];
    final newDescTitle = newDesc is Map ? newDesc['title'] : null;
    final btnLeft = dialogMap['btn_left'];
    final btnRight = dialogMap['btn_right'];

    return BangumiPayInfo(
      isPaid: pay == 1 || payPackPaid == 1,
      isVip: vipStatus == 1,
      realPrice: result['real_price']?.toString().trim() ?? '',
      dialogTitle: dialogMap['title']?.toString().trim() ?? '',
      dialogDesc: _firstNonEmpty([dialogMap['desc'], newDescTitle]),
      leftButtonTitle:
          btnLeft is Map ? (btnLeft['title']?.toString().trim() ?? '') : '',
      rightButtonTitle:
          btnRight is Map ? (btnRight['title']?.toString().trim() ?? '') : '',
      purchaseUrl: _fallbackUrl(seasonId),
    );
  }
}
