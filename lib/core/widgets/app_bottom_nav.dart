import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:str_mobile/core/theme/brand_assets.dart';
import 'package:str_mobile/features/notifications/notifications_feature.dart';
import 'package:str_mobile/shared/widgets/brand/ds_bottom_nav.dart';

/// Bottom navigation bridge that wires [StatefulNavigationShell] to the
/// brand [DsBottomNav] primitive.
class AppBottomNav extends ConsumerWidget {
  const AppBottomNav({required this.shell, super.key});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadCountProvider).valueOrNull ?? 0;

    return DsBottomNav(
      currentIndex: shell.currentIndex,
      onTap: (index) => shell.goBranch(
        index,
        initialLocation: index == shell.currentIndex,
      ),
      items: [
        const DsBottomNavItem.brand(
          label: 'Главная',
          brandAsset: BrandIcons.home,
        ),
        const DsBottomNavItem.brand(
          label: 'Каталог',
          brandAsset: BrandIcons.shop,
        ),
        const DsBottomNavItem.brand(
          label: 'Заявки',
          brandAsset: BrandIcons.document,
        ),
        const DsBottomNavItem.brand(
          label: 'Чат',
          brandAsset: BrandIcons.chat,
        ),
        DsBottomNavItem.brand(
          label: 'Профиль',
          brandAsset: BrandIcons.person,
          badgeCount: unread > 0 ? unread : null,
        ),
      ],
    );
  }
}
