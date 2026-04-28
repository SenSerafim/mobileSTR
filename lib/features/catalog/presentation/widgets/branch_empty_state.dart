import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

// ignore_for_file: directives_ordering — grouped by feature for readability.
import 'package:go_router/go_router.dart';

import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/features/branding/presentation/providers/branding_provider.dart';
import 'package:str_mobile/features/catalog/domain/entities/catalog_branch.dart';
import 'package:str_mobile/features/home/data/providers.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';

/// Friendly empty state shown when a branch has no offers/masters in the
/// current city. Surfaces the franchise customer phone (or the brand-level
/// fallback) so the user can talk to a human when the digital flow runs dry.
///
/// Used in:
/// - `CategoryPage` — when offers list is empty for a real category branch
///   (materials/equipment/tools).
/// - `MastersBranchPage` — when no masters match the active specialization.
class BranchEmptyState extends ConsumerWidget {
  const BranchEmptyState({required this.kind, super.key});

  final BranchKind kind;

  String get _kindNounAccusative {
    // Used inside the secondary CTA «Хотите разместить свой ... у нас?».
    switch (kind) {
      case BranchKind.materials:
        return 'товар или магазин';
      case BranchKind.equipment:
        return 'технику для аренды';
      case BranchKind.tools:
        return 'инструмент для аренды';
      case BranchKind.masters:
        return 'свои услуги мастера';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final descriptor = BranchDescriptor.of(kind);
    final cityContacts = ref.watch(cityContactsProvider).valueOrNull;
    final brandingAsync = ref.watch(brandingProvider);
    final brandingPhone = brandingAsync.valueOrNull?.phone;

    // Prefer city customer phone (franchise-scoped) — it's the leader in this
    // city. Fall back to global brand phone only if city has no contacts.
    final phone = (cityContacts?.customerPhone.isNotEmpty ?? false)
        ? cityContacts!.customerPhone
        : (brandingPhone != null && brandingPhone.isNotEmpty
            ? brandingPhone
            : null);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const DsMascot(emotion: DsMascotEmotion.neutral, size: 96),
          const SizedBox(height: AppSpacing.md),
          Text(
            descriptor.emptyHeadline,
            textAlign: TextAlign.center,
            style: AppTypography.headingLG.copyWith(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              height: 1.1,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Позвоните нам — возможно, мы что-то придумаем именно для вас.',
            textAlign: TextAlign.center,
            style: AppTypography.bodySM.copyWith(
              color: AppColors.darkGrey,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
          if (phone != null) ...[
            const SizedBox(height: AppSpacing.md),
            _CallButton(
              phone: phone,
              source: cityContacts?.isFranchise ?? false ? 'franchise' : 'brand',
            ),
            const SizedBox(height: AppSpacing.md),
            _PartnerCard(
              kindAccusative: _kindNounAccusative,
              phone: phone,
            ),
          ] else if (brandingAsync.isLoading)
            const Padding(
              padding: EdgeInsets.only(top: AppSpacing.md),
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: AppColors.yellow,
                ),
              ),
            ),
          if (kind == BranchKind.masters) ...[
            const SizedBox(height: AppSpacing.sm),
            _BecomeMasterButton(
              onTap: () => context.pushNamed(AppRoutes.becomeMasterName),
            ),
          ],
        ],
      ),
    );
  }
}

class _BecomeMasterButton extends StatelessWidget {
  const _BecomeMasterButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: 12,
        ),
        decoration: BoxDecoration(
          color: AppColors.black,
          borderRadius: AppRadii.borderFull,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.person_add_alt_rounded,
              size: 18,
              color: AppColors.yellow,
            ),
            const SizedBox(width: 8),
            Text(
              'Стать мастером',
              style: AppTypography.bodyMD.copyWith(
                fontWeight: FontWeight.w900,
                color: AppColors.yellow,
                letterSpacing: -0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CallButton extends StatelessWidget {
  const _CallButton({required this.phone, required this.source});

  final String phone;
  final String source;

  String _pretty(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length != 11) return raw;
    return '+${digits[0]} (${digits.substring(1, 4)}) '
        '${digits.substring(4, 7)}-'
        '${digits.substring(7, 9)}-${digits.substring(9, 11)}';
  }

  Future<void> _call(BuildContext context) async {
    unawaited(HapticFeedback.lightImpact());
    final digits = phone.replaceAll(RegExp(r'[^+\d]'), '');
    final uri = Uri.parse('tel:$digits');
    if (!await launchUrl(uri)) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось открыть набор номера')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: () => _call(context),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: 14,
        ),
        decoration: BoxDecoration(
          color: AppColors.yellow,
          borderRadius: AppRadii.borderFull,
          boxShadow: [
            BoxShadow(
              color: AppColors.yellow.withValues(alpha: 0.4),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.phone_in_talk_rounded,
              size: 18,
              color: AppColors.black,
            ),
            const SizedBox(width: 8),
            Text(
              _pretty(phone),
              style: AppTypography.bodyMD.copyWith(
                fontWeight: FontWeight.w900,
                color: AppColors.black,
                letterSpacing: -0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PartnerCard extends StatelessWidget {
  const _PartnerCard({required this.kindAccusative, required this.phone});

  final String kindAccusative;
  final String phone;

  Future<void> _call(BuildContext context) async {
    unawaited(HapticFeedback.lightImpact());
    final digits = phone.replaceAll(RegExp(r'[^+\d]'), '');
    final uri = Uri.parse('tel:$digits');
    if (!await launchUrl(uri)) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось открыть набор номера')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: () => _call(context),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.cloud,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: AppColors.mist),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: AppColors.black,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.handshake_rounded,
                size: 20,
                color: AppColors.yellow,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Хотите разместить $kindAccusative у нас?',
                    style: AppTypography.bodySM.copyWith(
                      fontWeight: FontWeight.w800,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Тоже звоните — обсудим условия партнёрства',
                    style: AppTypography.caption.copyWith(
                      color: AppColors.darkGrey,
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: AppColors.darkGrey,
            ),
          ],
        ),
      ),
    );
  }
}
