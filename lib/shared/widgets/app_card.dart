import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/shared/widgets/brand/ds_card.dart';

/// Thin compatibility wrapper around [DsCard].
class AppCard extends StatelessWidget {
  const AppCard({
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.xl),
    this.onTap,
    this.elevated = false,
    super.key,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    return DsCard(
      padding: padding,
      onTap: onTap,
      elevated: elevated,
      child: child,
    );
  }
}
