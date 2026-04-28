import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/core/theme/brand_assets.dart';
import 'package:str_mobile/features/branding/presentation/providers/branding_provider.dart';
import 'package:str_mobile/shared/widgets/brand/ds_primary_button.dart';
import 'package:url_launcher/url_launcher.dart';

/// Yellow footer plate with the neutral mascot and a call-support CTA.
/// Falls back gracefully if the branding phone is empty (just omits the
/// button rather than trying to launch an invalid tel: URL).
class HomeSupportCta extends ConsumerWidget {
  const HomeSupportCta({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final branding = ref.watch(brandingProvider).valueOrNull;
    final phone = branding?.supportPhone.isNotEmpty ?? false
        ? branding!.supportPhone
        : branding?.phone ?? '';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.yellow,
          borderRadius: BorderRadius.circular(AppRadii.xl),
          boxShadow: [
            BoxShadow(
              color: AppColors.yellow.withValues(alpha: 0.35),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Image.asset(
              BrandMascots.neutralOnYellow,
              width: 96,
              height: 96,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Не знаете, с чего начать?',
                    style: AppTypography.headingSM.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: AppColors.black,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Напишите нам — подскажем решение.',
                    style: AppTypography.bodySM.copyWith(
                      fontSize: 12,
                      color: AppColors.black.withValues(alpha: 0.7),
                      fontWeight: FontWeight.w500,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  if (phone.isNotEmpty)
                    DsPrimaryButton.dark(
                      label: 'Позвонить',
                      size: DsButtonSize.sm,
                      trailingIcon: Icons.phone_rounded,
                      onPressed: () => _dial(phone),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _dial(String phone) async {
    final uri = Uri(scheme: 'tel', path: phone);
    await launchUrl(uri);
  }
}
