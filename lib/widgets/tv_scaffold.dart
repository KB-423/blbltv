import 'package:flutter/material.dart';

import '../core/theme/tv_design_system.dart';

/// TV 页面脚手架容器，保证 Overscan 防切边安全边距
/// 注意：
/// 1. 外层 TvMainShell 已提供根 Scaffold，此处采用 Container 避免嵌套 Scaffold 造成的焦点作用域孤立隔离
/// 2. 具备响应式自适应边距：针对常见 540P/720P TV 分辨率收紧间距，释放充足的可用内容区
class TvScaffold extends StatelessWidget {
  final Widget body;
  final Widget? header;
  final EdgeInsetsGeometry? padding;
  final Color? backgroundColor;

  const TvScaffold({
    super.key,
    required this.body,
    this.header,
    this.padding,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final size = MediaQuery.sizeOf(context);
    final bool isCompact = size.height <= 650;

    final double horizontalPadding = isCompact
        ? tokens.pageInset - 16
        : tokens.pageInset;
    final responsivePadding =
        padding ??
        EdgeInsetsDirectional.fromSTEB(
          horizontalPadding,
          isCompact ? 10.0 : 18.0,
          horizontalPadding,
          isCompact ? 18.0 : 28.0,
        );

    return Container(
      decoration: BoxDecoration(color: backgroundColor ?? Colors.transparent),
      child: Material(
        color: Colors.transparent,
        child: SafeArea(
          child: Padding(
            padding: responsivePadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (header != null) ...[
                  header!,
                  SizedBox(height: isCompact ? 12.0 : tokens.sectionGap),
                ],
                Expanded(child: body),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
