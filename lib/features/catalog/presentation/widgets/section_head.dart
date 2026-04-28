import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_typography.dart';

/// Small all-caps eyebrow + punchy title pair used across catalog pages.
class CatalogEyebrow extends StatelessWidget {
  const CatalogEyebrow({
    required this.eyebrow,
    required this.title,
    super.key,
  });

  final String eyebrow;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          eyebrow.toUpperCase(),
          style: AppTypography.caption.copyWith(
            color: AppColors.darkGrey,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          title,
          style: AppTypography.headingLG.copyWith(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            height: 1.1,
          ),
        ),
      ],
    );
  }
}

/// Section title row: bold title on the left, optional grey count / action on
/// the right. Used in every list section.
class CatalogSectionHead extends StatelessWidget {
  const CatalogSectionHead({
    required this.title,
    this.count,
    super.key,
  });

  final String title;
  final String? count;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Text(
            title,
            style: AppTypography.headingMD.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        if (count != null)
          Text(
            count!,
            style: AppTypography.caption.copyWith(
              color: AppColors.darkGrey,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
      ],
    );
  }
}

/// Pill-shaped badge — used for discount / hit / new / stock labels inside
/// offer cards and hero sections.
class CatalogBadge extends StatelessWidget {
  const CatalogBadge({
    required this.label,
    required this.bg,
    required this.fg,
    super.key,
  });

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadii.borderFull,
      ),
      child: Text(
        label,
        style: AppTypography.caption.copyWith(
          color: fg,
          fontSize: 9.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}
