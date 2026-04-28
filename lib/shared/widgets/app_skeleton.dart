import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';

/// Shimmer placeholder — brand grey tones.
class AppSkeleton extends StatelessWidget {
  const AppSkeleton({
    this.width,
    this.height = 16,
    this.borderRadius,
    super.key,
  });

  final double? width;
  final double height;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: AppColors.cloud,
      highlightColor: AppColors.pageBg,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: AppColors.cloud,
          borderRadius: borderRadius ?? AppRadii.borderSm,
        ),
      ),
    );
  }
}
