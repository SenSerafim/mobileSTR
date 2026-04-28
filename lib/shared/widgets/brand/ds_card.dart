import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_shadows.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/shared/widgets/brand/ds_pressable.dart';

/// Generic brand card container — white surface, large radius, hair-line
/// border, soft drop shadow.
class DsCard extends StatelessWidget {
  const DsCard({
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.margin,
    this.radius = AppRadii.lg,
    this.onTap,
    this.elevated = false,
    this.borderless = false,
    super.key,
  });

  final Widget child;
  final EdgeInsets padding;
  final EdgeInsets? margin;
  final double radius;
  final VoidCallback? onTap;
  final bool elevated;
  final bool borderless;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<AppColorsExt>();
    final bg = ext?.cardBg ?? AppColors.white;
    final border = ext?.border ?? AppColors.mist;

    final body = Container(
      padding: padding,
      margin: margin,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(radius),
        border: borderless ? null : Border.all(color: border),
        boxShadow: elevated ? AppShadows.md : AppShadows.sm,
      ),
      child: child,
    );

    if (onTap == null) return body;
    return DsPressable(onTap: onTap, child: body);
  }
}
