import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_colors.dart';

/// Centered loader — yellow ring on a black bubble, brand-accurate.
class AppLoadingView extends StatelessWidget {
  const AppLoadingView({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 56,
        height: 56,
        padding: const EdgeInsets.all(14),
        decoration: const BoxDecoration(
          color: AppColors.black,
          shape: BoxShape.circle,
        ),
        child: const CircularProgressIndicator(
          strokeWidth: 2.5,
          valueColor: AlwaysStoppedAnimation(AppColors.yellow),
        ),
      ),
    );
  }
}
