import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/features/geo/geo_feature.dart';
import 'package:str_mobile/features/profile/profile_feature.dart';
import 'package:str_mobile/shared/widgets/brand/ds_pressable.dart';

/// Compact profile hero — horizontal card layout.
///
/// Earlier the hero was a 400+px brand-gradient block with a giant 116
/// avatar, two soft halos, full wordmark and a free-floating stat strip
/// overlapping it from below. It read as "the photo took over half the
/// screen" and the greeting/menu got pushed off-screen.
///
/// New layout (~190 dp incl. safe-area on a 360-dp phone):
///   1. Tiny eyebrow row: greeting (left) + settings button (right).
///   2. White hero card: 60-px avatar with subtle yellow ring + name +
///      pretty phone + tap-anywhere "edit" affordance.
///   3. Single-line pills row: verified / rating / city (data-driven).
///
/// Visual language stays brand-aligned (yellow as accent, black ink,
/// rounded 20-px plates) but trades the billboard for a calm header
/// that lets the menu list breathe and matches modern iOS/Android
/// settings affordances.
class ProfileHeroDark extends ConsumerWidget {
  const ProfileHeroDark({
    required this.user,
    this.cityName,
    super.key,
  });

  final UserProfile user;

  /// Optional pre-resolved city name. Defaults to looking up via
  /// [cityNameLookupProvider]; the city pill stays hidden if unknown.
  final String? cityName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final displayName = (user.name == null || user.name!.trim().isEmpty)
        ? 'Ваш профиль'
        : user.name!.trim();
    final resolvedCityName = cityName ?? _resolveCityName(ref, user.cityId);
    final greeting = _greetingForName(displayName);

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.xs2,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _EyebrowRow(greeting: greeting),
            const SizedBox(height: AppSpacing.sm),
            _HeroCard(
              user: user,
              displayName: displayName,
              onEdit: () => context.pushNamed(AppRoutes.editProfileName),
            ),
            const SizedBox(height: AppSpacing.sm),
            _HeroPills(user: user, cityName: resolvedCityName),
          ],
        ),
      ),
    );
  }

  String? _resolveCityName(WidgetRef ref, String? cityId) {
    if (cityId == null) return null;
    final lookup = ref.watch(cityNameLookupProvider).valueOrNull;
    return lookup?[cityId]?.name;
  }

  /// First-name greeting when we have one, generic otherwise. Keeps the
  /// header friendly without leaking surname into the eyebrow line.
  String _greetingForName(String displayName) {
    if (displayName == 'Ваш профиль') return 'Здравствуйте';
    final first = displayName.split(RegExp(r'\s+')).first;
    return 'Привет, $first';
  }
}

class _EyebrowRow extends StatelessWidget {
  const _EyebrowRow({required this.greeting});
  final String greeting;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Text(
                greeting,
                style: AppTypography.headingSM.copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.black,
                  letterSpacing: -0.2,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(width: 6),
              const Text('👋', style: TextStyle(fontSize: 16)),
            ],
          ),
        ),
        _IconButton(
          icon: Icons.settings_rounded,
          onTap: () => context.pushNamed(AppRoutes.settingsName),
        ),
      ],
    );
  }
}

class _IconButton extends StatelessWidget {
  const _IconButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.cloud),
        ),
        alignment: Alignment.center,
        child: Icon(icon, size: 18, color: AppColors.black),
      ),
    );
  }
}

/// White plate with avatar + name/phone column + edit chevron. Tapping
/// anywhere on the card opens the edit-profile screen — the chevron is
/// a visual hint, not a separate hit target.
class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.user,
    required this.displayName,
    required this.onEdit,
  });

  final UserProfile user;
  final String displayName;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onEdit,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm + 2,
          vertical: AppSpacing.sm + 2,
        ),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: AppColors.cloud),
        ),
        child: Row(
          children: [
            _Avatar(user: user),
            const SizedBox(width: AppSpacing.sm + 2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.headingMD.copyWith(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: AppColors.black,
                      height: 1.15,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    _prettyPhone(user.phone),
                    style: AppTypography.bodySM.copyWith(
                      fontSize: 13,
                      color: AppColors.darkGrey,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.1,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppColors.pageBg,
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.edit_rounded,
                size: 14,
                color: AppColors.black,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 60-dp avatar with a subtle yellow ring + small lightning badge. Falls
/// back to initials over a graphite gradient when the user has no
/// uploaded picture.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.user});
  final UserProfile user;

  static const double _size = 60;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _size,
      height: _size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: _size,
            height: _size,
            padding: const EdgeInsets.all(2.5),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.yellow,
            ),
            child: Container(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.white,
              ),
              padding: const EdgeInsets.all(2),
              child: ClipOval(
                child: user.avatarUrl != null
                    ? CachedNetworkImage(
                        imageUrl: user.avatarUrl!,
                        fit: BoxFit.cover,
                        placeholder: (_, __) =>
                            const ColoredBox(color: AppColors.cloud),
                        errorWidget: (_, __, ___) =>
                            _AvatarFallback(name: user.name),
                      )
                    : _AvatarFallback(name: user.name),
              ),
            ),
          ),
          if (user.phoneVerified)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: AppColors.yellow,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.white, width: 2),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.check_rounded,
                  size: 11,
                  color: AppColors.black,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AvatarFallback extends StatelessWidget {
  const _AvatarFallback({required this.name});
  final String? name;

  /// "Иван Петров" → "ИП", "Иван" → "И", null/empty → person icon.
  String? _initials() {
    if (name == null) return null;
    final parts =
        name!.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return null;
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final initials = _initials();
    return Container(
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1F1F1F), Color(0xFF000000)],
        ),
      ),
      alignment: Alignment.center,
      child: initials != null
          ? Text(
              initials,
              style: AppTypography.headingMD.copyWith(
                color: AppColors.yellow,
                fontSize: 18,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.2,
              ),
            )
          : const Icon(
              Icons.person_rounded,
              size: 28,
              color: AppColors.yellow,
            ),
    );
  }
}

/// Data-driven status pills (verified-phone / master rating / city).
/// Wraps gracefully on narrow screens; absent data → no pill, not a
/// placeholder.
class _HeroPills extends StatelessWidget {
  const _HeroPills({required this.user, required this.cityName});
  final UserProfile user;
  final String? cityName;

  @override
  Widget build(BuildContext context) {
    final pills = <Widget>[];
    final master = user.masterProfile;
    if (master != null && master.rating > 0) {
      pills.add(
        _Pill(
          bg: AppColors.black,
          fg: AppColors.white,
          iconColor: AppColors.yellow,
          icon: Icons.star_rounded,
          label: master.rating.toStringAsFixed(1),
        ),
      );
    }
    if (cityName != null && cityName!.isNotEmpty) {
      pills.add(
        _Pill(
          bg: AppColors.white,
          fg: AppColors.black,
          icon: Icons.place_rounded,
          label: cityName!,
          border: true,
        ),
      );
    }
    if (user.phoneVerified) {
      pills.add(
        const _Pill(
          bg: AppColors.yellowSoft,
          fg: AppColors.black,
          icon: Icons.verified_rounded,
          label: 'Аккаунт подтверждён',
        ),
      );
    }
    if (pills.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: pills,
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.bg,
    required this.fg,
    required this.icon,
    required this.label,
    this.iconColor,
    this.border = false,
  });
  final Color bg;
  final Color fg;
  final Color? iconColor;
  final IconData icon;
  final String label;
  final bool border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadii.borderFull,
        border: border ? Border.all(color: AppColors.cloud) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: iconColor ?? fg),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppTypography.caption.copyWith(
              color: fg,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

String _prettyPhone(String raw) {
  // +7XXXXXXXXXX → +7 (XXX) XXX-XX-XX. Tolerant: returns the raw string
  // for anything that doesn't fit the expected layout.
  final digits = raw.replaceAll(RegExp(r'\D'), '');
  if (digits.length != 11 || !raw.startsWith('+')) return raw;
  return '+${digits[0]} (${digits.substring(1, 4)}) '
      '${digits.substring(4, 7)}-${digits.substring(7, 9)}-${digits.substring(9, 11)}';
}
