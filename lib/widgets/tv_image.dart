import 'package:flutter/material.dart';
import '../core/constants/api_constants.dart';
import '../core/theme/tv_theme.dart';

/// 适用于 TV 端并携带 B 站防盗链 Referer 的网络图片组件
typedef TvImage = TvNetworkImage;

class TvNetworkImage extends StatelessWidget {
  final String imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final bool isBackground;

  const TvNetworkImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.isBackground = false,
  });

  @override
  Widget build(BuildContext context) {
    if (imageUrl.isEmpty) {
      return _buildPlaceholder();
    }

    // 格式化 B 站图片 URL 协议头 (去除 // 开头问题)
    String formattedUrl = imageUrl;
    if (formattedUrl.startsWith('//')) {
      formattedUrl = 'https:$formattedUrl';
    } else if (formattedUrl.startsWith('http://')) {
      formattedUrl = formattedUrl.replaceFirst('http://', 'https://');
    }

    // TV 硬件与网络优化 (SPEC-007):
    // 1. 约束解码分辨率：若无显式尺寸则默认以 480x270 解码，杜绝 4K 原图解码为 ARGB 撑爆 TV 显存
    // 2. B 站官方 CDN 智能 WebP 转码：为封面/头像自动附加裁切参数，减少 90%+ 下载体积与传输延迟
    int cacheW;
    int cacheH;

    if (isBackground) {
      cacheW = 1280;
      cacheH = 720;
    } else if (width != null && width!.isFinite && height != null && height!.isFinite) {
      cacheW = (width! * 1.5).toInt().clamp(60, 960);
      cacheH = (height! * 1.5).toInt().clamp(60, 540);
    } else if (width != null && width!.isFinite) {
      cacheW = (width! * 1.5).toInt().clamp(60, 960);
      cacheH = (cacheW * 9 / 16).toInt().clamp(60, 540);
    } else if (height != null && height!.isFinite) {
      cacheH = (height! * 1.5).toInt().clamp(60, 540);
      cacheW = (cacheH * 16 / 9).toInt().clamp(60, 960);
    } else {
      cacheW = 480;
      cacheH = 270;
    }

    // B 站 CDN 智能 WebP 后缀注入
    if ((formattedUrl.contains('hdslb.com') || formattedUrl.contains('bili')) &&
        !formattedUrl.contains('@')) {
      if (isBackground) {
        formattedUrl = '$formattedUrl@1280w_720h_1c.webp';
      } else {
        formattedUrl = '$formattedUrl@${cacheW}w_${cacheH}h_1c.webp';
      }
    }

    Widget image = Image.network(
      formattedUrl,
      width: width,
      height: height,
      cacheWidth: cacheW,
      cacheHeight: cacheH,
      fit: fit,
      headers: const {
        'Referer': ApiConstants.defaultReferer,
        'User-Agent': ApiConstants.defaultUserAgent,
      },
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return _buildPlaceholder();
      },
      errorBuilder: (context, error, stackTrace) {
        return _buildErrorWidget();
      },
    );

    if (borderRadius != null) {
      image = ClipRRect(borderRadius: borderRadius!, child: image);
    }

    return image;
  }

  Widget _buildPlaceholder() {
    return Container(
      width: width,
      height: height,
      color: TvTheme.tvSurfaceLight,
      child: const Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2.0,
            valueColor: AlwaysStoppedAnimation<Color>(TvTheme.biliPink),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorWidget() {
    return Container(
      width: width,
      height: height,
      color: TvTheme.tvSurface,
      child: const Icon(
        Icons.broken_image_rounded,
        color: TvTheme.tvTextDisabled,
        size: 28,
      ),
    );
  }
}

