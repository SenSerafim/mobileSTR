import 'package:flutter/material.dart';

import 'package:str_mobile/core/config/app_constants.dart';
import 'package:str_mobile/core/theme/app_colors.dart';

/// Star rating with 0.5 step — tinted with the brand yellow.
class AppStarRating extends StatelessWidget {
  const AppStarRating({
    required this.value,
    this.onChanged,
    this.size = 28,
    super.key,
  }) : assert(value >= 0 && value <= AppConstants.maxRating, 'value in [0,5]');

  final double value;
  final ValueChanged<double>? onChanged;
  final double size;

  bool get readOnly => onChanged == null;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        final starIndex = i + 1;
        IconData icon;
        if (value >= starIndex) {
          icon = Icons.star_rounded;
        } else if (value >= starIndex - 0.5) {
          icon = Icons.star_half_rounded;
        } else {
          icon = Icons.star_outline_rounded;
        }
        final active = value >= starIndex - 0.5;
        final color = active ? AppColors.yellow : AppColors.mist;

        return GestureDetector(
          onTapDown: readOnly
              ? null
              : (details) {
                  final box = context.findRenderObject()! as RenderBox;
                  final local = box.globalToLocal(details.globalPosition);
                  final perStar = size;
                  final starStart = i * perStar;
                  final offset = local.dx - starStart;
                  final isHalf = offset < perStar / 2;
                  final next = starIndex - (isHalf ? 0.5 : 0);
                  final clamped = next
                      .clamp(
                        AppConstants.minRating,
                        AppConstants.maxRating,
                      )
                      .toDouble();
                  onChanged!(clamped);
                },
          child: Icon(icon, size: size, color: color),
        );
      }),
    );
  }
}
