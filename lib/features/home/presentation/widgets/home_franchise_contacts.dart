// ignore_for_file: directives_ordering

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/features/chat/chat_feature.dart';
import 'package:str_mobile/features/geo/geo_feature.dart';
import 'package:str_mobile/features/home/data/providers.dart';
import 'package:str_mobile/shared/widgets/brand/ds_pressable.dart';

/// City-scoped franchisee contacts plate — replaces the legacy
/// "Выгодно сейчас" promo block on the home page.
///
/// Backed by [cityContactsProvider] (`GET /geo/cities/:id/contacts`).
/// When the user picks a different city, the global city-change
/// invalidator resets this provider and the plate re-fetches.
///
/// Layout:
///   ┌─ "Ваш город обслуживает" eyebrow
///   ├─ Franchise name (h17 w900)
///   ├─ "Возникли трудности? …" hint paragraph
///   ├─ Phone row    — taps trigger `tel:` launcher
///   ├─ (optional) address line
///   └─ "Написать"   — yellow CTA, opens support chat room
///
/// When the backend resolves to `brand_fallback` (no city leader yet),
/// the plate still renders, but with a generic "Поддержка бренда"
/// label so the user knows who they're contacting.
class HomeFranchiseContactsCard extends ConsumerWidget {
  const HomeFranchiseContactsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(cityContactsProvider);
    final contacts = async.valueOrNull;

    if (async.isLoading && contacts == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: _ContactsSkeleton(),
      );
    }
    if (contacts == null || !contacts.hasPhone) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: _ContactsPlate(contacts: contacts),
    );
  }
}

class _ContactsPlate extends ConsumerWidget {
  const _ContactsPlate({required this.contacts});

  final CityContacts contacts;

  String _eyebrow() => contacts.isFranchise
      ? 'ВАШ ГОРОД ОБСЛУЖИВАЕТ'
      : 'ПОДДЕРЖКА БРЕНДА';

  String _displayName() {
    final raw = contacts.franchiseName?.trim() ?? '';
    return raw.isEmpty ? 'Доктор Строй' : raw;
  }

  /// "+78442001234" → "+7 (844) 200-12-34". Falls back to the raw
  /// string when the input doesn't match the 11-digit Russian shape.
  String _prettyPhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length != 11) return raw;
    return '+${digits[0]} (${digits.substring(1, 4)}) '
        '${digits.substring(4, 7)}-'
        '${digits.substring(7, 9)}-${digits.substring(9, 11)}';
  }

  Future<void> _callPhone(BuildContext context) async {
    unawaited(HapticFeedback.lightImpact());
    final digits = contacts.customerPhone.replaceAll(RegExp(r'[^+\d]'), '');
    final uri = Uri.parse('tel:$digits');
    if (!await launchUrl(uri)) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось открыть набор номера')),
      );
    }
  }

  Future<void> _openChat(BuildContext context, WidgetRef ref) async {
    unawaited(HapticFeedback.lightImpact());
    final messenger = ScaffoldMessenger.of(context);
    try {
      final room =
          await ref.read(chatRemoteDatasourceProvider).openSupportRoom();
      if (!context.mounted) return;
      // Use `goNamed` (not push) so we cross StatefulShellBranch from
      // home → chat just like the profile page support entry does.
      context.goNamed(
        AppRoutes.chatRoomName,
        pathParameters: {'roomId': room.id},
      );
    } on Object {
      if (!context.mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Не удалось открыть чат')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md + 2,
        AppSpacing.md,
        AppSpacing.md + 2,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.cloud),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _eyebrow(),
            style: AppTypography.caption.copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: AppColors.darkGrey,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _displayName(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.headingMD.copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: AppColors.black,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Возникли трудности или не знаете, что выбрать? '
            'Напишите или позвоните — поможем разобраться.',
            style: AppTypography.bodySM.copyWith(
              fontSize: 13,
              color: AppColors.darkGrey,
              fontWeight: FontWeight.w500,
              height: 1.4,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          // Phone row — tap to call.
          DsPressable(
            onTap: () => unawaited(_callPhone(context)),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm + 2,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: AppColors.pageBg,
                borderRadius: BorderRadius.circular(AppRadii.md),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: AppColors.black,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.phone_rounded,
                      size: 18,
                      color: AppColors.yellow,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm + 2),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Позвонить',
                          style: AppTypography.caption.copyWith(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkGrey,
                            letterSpacing: 0.4,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _prettyPhone(contacts.customerPhone),
                          style: AppTypography.headingSM.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: AppColors.black,
                            letterSpacing: -0.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: AppColors.lightGrey,
                  ),
                ],
              ),
            ),
          ),
          if ((contacts.customerAddress?.trim() ?? '').isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.place_outlined,
                    size: 14,
                    color: AppColors.lightGrey,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      contacts.customerAddress!.trim(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.darkGrey,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm + 2),
          // Secondary CTA — recruiting funnel. Outlined so it reads
          // as adjacent-but-subordinate to the yellow chat button
          // below, not as a competing primary action.
          DsPressable(
            onTap: () {
              unawaited(HapticFeedback.selectionClick());
              context.pushNamed(AppRoutes.becomeMasterName);
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm + 2,
                vertical: 12,
              ),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: AppRadii.borderFull,
                border: Border.all(color: AppColors.black, width: 1.4),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.handyman_rounded,
                    size: 16,
                    color: AppColors.black,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Хотите стать мастером?',
                    style: AppTypography.headingSM.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.black,
                      letterSpacing: -0.1,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 14,
                    color: AppColors.black,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          // Yellow CTA — primary action: написать в чат.
          DsPressable(
            onTap: () => unawaited(_openChat(context, ref)),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.yellow,
                borderRadius: AppRadii.borderFull,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.yellow.withValues(alpha: 0.32),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.chat_bubble_rounded,
                    size: 16,
                    color: AppColors.black,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Написать в чат',
                    style: AppTypography.headingSM.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: AppColors.black,
                      letterSpacing: -0.1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ContactsSkeleton extends StatelessWidget {
  const _ContactsSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 220,
      decoration: BoxDecoration(
        color: AppColors.pageBg,
        borderRadius: BorderRadius.circular(AppRadii.lg),
      ),
    );
  }
}
