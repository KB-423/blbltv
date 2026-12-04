import 'package:flutter/material.dart';

import '../core/theme/tv_design_system.dart';

/// Shared editorial header for first-level TV pages.
class TvPageHeader extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String? description;
  final Widget? trailing;

  const TvPageHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    this.description,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 18,
                    height: 2,
                    decoration: BoxDecoration(
                      color: tokens.accent,
                      borderRadius: tokens.pillRadius,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    eyebrow,
                    style: textTheme.labelLarge?.copyWith(
                      color: tokens.textMuted,
                      fontSize: 11.5,
                      letterSpacing: 0.8,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: textTheme.headlineMedium?.copyWith(
                    color: tokens.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (description != null) ...[
                const SizedBox(height: 5),
                Text(
                  description!,
                  style: textTheme.bodyMedium?.copyWith(
                    color: tokens.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 24), trailing!],
      ],
    );
  }
}
