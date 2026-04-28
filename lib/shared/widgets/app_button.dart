import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/shared/widgets/brand/ds_primary_button.dart';

/// Legacy button API kept for compatibility with existing feature pages.
/// All variants now delegate to the brand [DsPrimaryButton].
class AppButton extends StatelessWidget {
  const AppButton({
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.md,
    this.isLoading = false,
    this.leading,
    this.trailing,
    this.fullWidth = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final bool isLoading;
  final Widget? leading;
  final Widget? trailing;
  final bool fullWidth;

  DsButtonSize get _dsSize {
    switch (size) {
      case AppButtonSize.sm:
        return DsButtonSize.sm;
      case AppButtonSize.md:
        return DsButtonSize.md;
      case AppButtonSize.lg:
        return DsButtonSize.lg;
      case AppButtonSize.xl:
        return DsButtonSize.xl;
    }
  }

  DsButtonVariant get _dsVariant {
    switch (variant) {
      case AppButtonVariant.primary:
        return DsButtonVariant.filled;
      case AppButtonVariant.secondary:
        return DsButtonVariant.dark;
      case AppButtonVariant.ghost:
        return DsButtonVariant.ghost;
      case AppButtonVariant.danger:
        return DsButtonVariant.filled;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (variant == AppButtonVariant.danger) {
      return Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(
                primary: AppColors.danger,
                onPrimary: AppColors.white,
              ),
        ),
        child: DsPrimaryButton(
          label: label,
          onPressed: onPressed,
          size: _dsSize,
          loading: isLoading,
          expanded: fullWidth,
        ),
      );
    }
    return DsPrimaryButton(
      label: label,
      onPressed: onPressed,
      size: _dsSize,
      variant: _dsVariant,
      loading: isLoading,
      expanded: fullWidth,
    );
  }
}

enum AppButtonVariant { primary, secondary, ghost, danger }

enum AppButtonSize { sm, md, lg, xl }
