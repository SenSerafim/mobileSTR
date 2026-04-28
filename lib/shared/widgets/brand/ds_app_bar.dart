import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/shared/widgets/brand/ds_pressable.dart';

/// Pops the nearest route; when there is nothing to pop (the page was reached
/// via `context.go`/`goNamed` or is the initial location), falls back to the
/// nearest section root so the user never gets trapped on a standalone screen.
void dsDefaultBack(BuildContext context) {
  final router = GoRouter.maybeOf(context);
  if (router != null && router.canPop()) {
    router.pop();
    return;
  }
  if (Navigator.of(context).canPop()) {
    Navigator.of(context).maybePop();
    return;
  }
  final location = GoRouterState.of(context).matchedLocation;
  context.go(_sectionRootFor(location));
}

String _sectionRootFor(String location) {
  if (location.startsWith('/master/')) return AppRoutes.masterDashboardPath;
  if (location.startsWith('/catalog/')) return AppRoutes.catalogPath;
  if (location.startsWith('/profile/')) return AppRoutes.profilePath;
  if (location.startsWith('/chat/')) return AppRoutes.chatPath;
  if (location.startsWith('/requests/')) return AppRoutes.requestsPath;
  if (location.startsWith('/orders/')) return AppRoutes.ordersPath;
  if (location.startsWith('/masters/')) return AppRoutes.mastersPath;
  // Profile-launched standalone screens — return to profile rather than
  // home so the user lands where they came from. None of these are deep-
  // linked from elsewhere in the client app.
  if (location.startsWith('/notifications')) return AppRoutes.profilePath;
  if (location.startsWith('/reviews-feed')) return AppRoutes.profilePath;
  if (location.startsWith('/legal/')) return AppRoutes.profilePath;
  return AppRoutes.homePath;
}

/// Minimal app bar used across the app.
///
/// Transparent background, circular yellow back button on the left ("<"),
/// centered title, optional trailing action. Brandbook pages 26-27 show this
/// exact pattern ("< Вернуться к заказам").
class DsAppBar extends StatelessWidget implements PreferredSizeWidget {
  const DsAppBar({
    this.title,
    this.leading,
    this.trailing,
    this.showBack = true,
    this.onBack,
    this.centerTitle = true,
    super.key,
  });

  final String? title;
  final Widget? leading;
  final Widget? trailing;
  final bool showBack;
  final VoidCallback? onBack;
  final bool centerTitle;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<AppColorsExt>();
    final textPrimary = ext?.textPrimary ?? AppColors.black;

    var effectiveLeading = leading;
    if (effectiveLeading == null && showBack) {
      // Always render a back button when `showBack` is on. Even if the
      // navigation stack is empty (page reached via `context.go` or deep
      // link), fall back to the home branch so the user never gets trapped
      // on a standalone screen without bottom nav.
      effectiveLeading = _BackButton(
        onTap: onBack ?? () => dsDefaultBack(context),
      );
    }

    return SafeArea(
      bottom: false,
      child: SizedBox(
        height: kToolbarHeight,
        child: NavigationToolbar(
          leading: effectiveLeading,
          middle: title == null
              ? null
              : Text(
                  title!,
                  style: AppTypography.headingSM.copyWith(color: textPrimary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
          trailing: trailing,
          centerMiddle: centerTitle,
          middleSpacing: AppSpacing.sm,
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xs),
      child: DsPressable(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(
            color: AppColors.yellow,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.chevron_left_rounded,
            size: 24,
            color: AppColors.black,
          ),
        ),
      ),
    );
  }
}
