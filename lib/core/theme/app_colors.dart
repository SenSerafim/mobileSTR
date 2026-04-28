import 'package:flutter/material.dart';

/// Доктор Строй brand color tokens.
///
/// Source: brand guidelines PDF
/// (`ДОКТОР_СТРОЙ_by_Choice_Первая_итерация_02_04_2026.pdf`).
/// Mirrored from `apps/web/tailwind.config.ts` in the STR v1.1 web repo.
///
/// Rule: no `Color(0x...)` outside this file and the generated theme.
/// For surface-aware palette use `Theme.of(context).extension<AppColorsExt>()!`.
class AppColors {
  const AppColors._();

  // ====================================================================
  // Brand primary — Yellow (Pantone 394 C, #EDE939)
  // ====================================================================
  static const Color yellow = Color(0xFFEDE939);
  static const Color yellowDark = Color(0xFFD4D033);
  static const Color yellowDeep = Color(0xFFB0AD2A);
  static const Color yellowSoft = Color(0xFFFDFAB3);
  static const Color yellowWash = Color(0xFFFEFDE8);

  // ====================================================================
  // Brand secondary — Blue + warm beige gradient partner
  // ====================================================================
  static const Color blue = Color(0xFF65ACE0);
  static const Color blueSoft = Color(0xFFECE4DC);

  /// Signature hero gradient used as background for master / object photos.
  static const Gradient brandGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [blue, blueSoft],
  );

  // ====================================================================
  // Ink — explicit mono ramp (no ColorScheme.fromSeed).
  // ====================================================================
  static const Color black = Color(0xFF000000);
  static const Color graphite = Color(0xFF1A1A1A);
  static const Color darkGrey = Color(0xFF5B5B5B); // brandbook "Dark grey"
  static const Color grey = Color(0xFF737373);
  static const Color lightGrey = Color(0xFFA3A3A3);
  static const Color mist = Color(0xFFD4D4D4);
  static const Color cloud = Color(0xFFE5E5E5);
  static const Color pageBg = Color(0xFFF0F0F0); // brandbook "Base grey"
  static const Color white = Color(0xFFFFFFFF);

  // ====================================================================
  // Order status — EXACT values from brandbook page "Статус заказа".
  // ====================================================================
  static const Color statusAcceptedBg = Color(0xFFCAD8FF);
  static const Color statusAcceptedFg = Color(0xFF2154D4); // Заказ принят

  static const Color statusFoundBg = Color(0xFFF1DBFF);
  static const Color statusFoundFg = Color(0xFF7030C3); // Нашли мастера

  static const Color statusSoonBg = Color(0xFFFFDDAD);
  static const Color statusSoonFg = Color(0xFFE1870B); // Почти у вас

  static const Color statusWorkingBg = Color(0xFFFBCBCD);
  static const Color statusWorkingFg = Color(0xFFC5242C); // Идет работа

  static const Color statusDoneBg = Color(0xFFB9EBC8);
  static const Color statusDoneFg = Color(0xFF06A438); // Все готово

  // ====================================================================
  // Semantic aliases (map to status tokens where appropriate).
  // ====================================================================
  static const Color success = statusDoneFg;
  static const Color successBg = statusDoneBg;

  static const Color warning = statusSoonFg;
  static const Color warningBg = statusSoonBg;

  static const Color danger = statusWorkingFg;
  static const Color dangerBg = statusWorkingBg;

  static const Color info = statusAcceptedFg;
  static const Color infoBg = statusAcceptedBg;

  // ====================================================================
  // Overlay scrim.
  // ====================================================================
  static const Color scrim = Color(0x99000000);
  static const Color scrimSoft = Color(0x40000000);

  /// Fully transparent — centralised so no file reaches for
  /// `Color(0x00000000)` directly.
  static const Color transparent = Color(0x00000000);

  // ====================================================================
  // Legacy aliases — kept temporarily so files that still import
  // `AppColors.copper500` / `graphite950` etc. compile while sprint-by-sprint
  // migration happens. These WILL BE REMOVED in sprint 13.
  // ====================================================================
  @Deprecated('Use AppColors.yellow')
  static const Color copper500 = yellow;
  @Deprecated('Use AppColors.yellowDark')
  static const Color copper600 = yellowDark;
  @Deprecated('Use AppColors.yellow')
  static const Color copper400 = yellow;
  @Deprecated('Use AppColors.yellowSoft')
  static const Color copper300 = yellowSoft;
  @Deprecated('Use AppColors.yellowSoft')
  static const Color copper200 = yellowSoft;
  @Deprecated('Use AppColors.yellowWash')
  static const Color copper100 = yellowWash;
  @Deprecated('Use AppColors.yellowWash')
  static const Color copper50 = yellowWash;

  @Deprecated('Use AppColors.black')
  static const Color graphite950 = black;
  @Deprecated('Use AppColors.graphite')
  static const Color graphite900 = graphite;
  @Deprecated('Use AppColors.graphite')
  static const Color graphite800 = graphite;
  @Deprecated('Use AppColors.darkGrey')
  static const Color graphite700 = darkGrey;
  @Deprecated('Use AppColors.darkGrey')
  static const Color graphite600 = darkGrey;
  @Deprecated('Use AppColors.grey')
  static const Color graphite500 = grey;
  @Deprecated('Use AppColors.lightGrey')
  static const Color graphite400 = lightGrey;
  @Deprecated('Use AppColors.lightGrey')
  static const Color graphite300 = lightGrey;
  @Deprecated('Use AppColors.mist')
  static const Color graphite200 = mist;
  @Deprecated('Use AppColors.cloud')
  static const Color graphite100 = cloud;
  @Deprecated('Use AppColors.pageBg')
  static const Color graphite50 = pageBg;

  @Deprecated('Use AppColors.success')
  static const Color success500 = success;
  @Deprecated('Use AppColors.successBg')
  static const Color success50 = successBg;
  @Deprecated('Use AppColors.warning')
  static const Color warning500 = warning;
  @Deprecated('Use AppColors.warningBg')
  static const Color warning50 = warningBg;
  @Deprecated('Use AppColors.danger')
  static const Color danger500 = danger;
  @Deprecated('Use AppColors.dangerBg')
  static const Color danger50 = dangerBg;
  @Deprecated('Use AppColors.info')
  static const Color info500 = info;
  @Deprecated('Use AppColors.infoBg')
  static const Color info50 = infoBg;

  @Deprecated('Use AppColors.white')
  static const Color surfacePrimary = white;
  @Deprecated('Use AppColors.pageBg')
  static const Color surfaceSecondary = pageBg;
  @Deprecated('Use AppColors.white')
  static const Color surfaceElevated = white;
  @Deprecated('Use AppColors.scrim')
  static const Color surfaceOverlay = scrim;
  @Deprecated('Use AppColorsExt.pageBg (dark)')
  static const Color surfacePrimaryDark = Color(0xFF0D0D0D);
  @Deprecated('Use AppColorsExt.cardBg (dark)')
  static const Color surfaceSecondaryDark = graphite;
  @Deprecated('Use AppColorsExt.elevatedBg (dark)')
  static const Color surfaceElevatedDark = Color(0xFF242424);
}

/// Surface-aware color tokens that flip between light and dark themes.
@immutable
class AppColorsExt extends ThemeExtension<AppColorsExt> {
  const AppColorsExt({
    required this.pageBg,
    required this.cardBg,
    required this.plateBg,
    required this.elevatedBg,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.border,
    required this.divider,
    required this.brandYellow,
    required this.brandBlack,
  });

  /// Light theme — white cards on #F0F0F0 page background.
  factory AppColorsExt.light() => const AppColorsExt(
        pageBg: AppColors.pageBg,
        cardBg: AppColors.white,
        plateBg: AppColors.white,
        elevatedBg: AppColors.white,
        textPrimary: AppColors.black,
        textSecondary: AppColors.darkGrey,
        textTertiary: AppColors.lightGrey,
        border: AppColors.mist,
        divider: AppColors.cloud,
        brandYellow: AppColors.yellow,
        brandBlack: AppColors.black,
      );

  /// Dark theme — true black page, graphite cards, yellow preserved.
  factory AppColorsExt.dark() => const AppColorsExt(
        pageBg: Color(0xFF0D0D0D),
        cardBg: AppColors.graphite,
        plateBg: AppColors.graphite,
        elevatedBg: Color(0xFF242424),
        textPrimary: AppColors.white,
        textSecondary: AppColors.mist,
        textTertiary: AppColors.lightGrey,
        border: Color(0xFF2A2A2A),
        divider: Color(0xFF242424),
        brandYellow: AppColors.yellow,
        brandBlack: AppColors.black,
      );

  final Color pageBg;
  final Color cardBg;
  final Color plateBg;
  final Color elevatedBg;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color border;
  final Color divider;
  final Color brandYellow;
  final Color brandBlack;

  // ====================================================================
  // Legacy alias getters (kept until all widgets migrate).
  // ====================================================================
  @Deprecated('Use pageBg')
  Color get surfacePrimary => cardBg;
  @Deprecated('Use pageBg')
  Color get surfaceSecondary => pageBg;
  @Deprecated('Use elevatedBg')
  Color get surfaceElevated => elevatedBg;
  @Deprecated('Use AppColors.scrim')
  Color get surfaceOverlay => AppColors.scrim;

  @override
  AppColorsExt copyWith({
    Color? pageBg,
    Color? cardBg,
    Color? plateBg,
    Color? elevatedBg,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? border,
    Color? divider,
    Color? brandYellow,
    Color? brandBlack,
  }) {
    return AppColorsExt(
      pageBg: pageBg ?? this.pageBg,
      cardBg: cardBg ?? this.cardBg,
      plateBg: plateBg ?? this.plateBg,
      elevatedBg: elevatedBg ?? this.elevatedBg,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      border: border ?? this.border,
      divider: divider ?? this.divider,
      brandYellow: brandYellow ?? this.brandYellow,
      brandBlack: brandBlack ?? this.brandBlack,
    );
  }

  @override
  AppColorsExt lerp(ThemeExtension<AppColorsExt>? other, double t) {
    if (other is! AppColorsExt) return this;
    return AppColorsExt(
      pageBg: Color.lerp(pageBg, other.pageBg, t)!,
      cardBg: Color.lerp(cardBg, other.cardBg, t)!,
      plateBg: Color.lerp(plateBg, other.plateBg, t)!,
      elevatedBg: Color.lerp(elevatedBg, other.elevatedBg, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      border: Color.lerp(border, other.border, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      brandYellow: Color.lerp(brandYellow, other.brandYellow, t)!,
      brandBlack: Color.lerp(brandBlack, other.brandBlack, t)!,
    );
  }
}

/// Status enum mapped to the brandbook's 5 order stages.
enum DsStatus {
  accepted, // Заказ принят
  found, // Нашли мастера
  soon, // Почти у вас
  working, // Идет работа
  done, // Все готово
}

extension DsStatusColors on DsStatus {
  Color get background {
    switch (this) {
      case DsStatus.accepted:
        return AppColors.statusAcceptedBg;
      case DsStatus.found:
        return AppColors.statusFoundBg;
      case DsStatus.soon:
        return AppColors.statusSoonBg;
      case DsStatus.working:
        return AppColors.statusWorkingBg;
      case DsStatus.done:
        return AppColors.statusDoneBg;
    }
  }

  Color get foreground {
    switch (this) {
      case DsStatus.accepted:
        return AppColors.statusAcceptedFg;
      case DsStatus.found:
        return AppColors.statusFoundFg;
      case DsStatus.soon:
        return AppColors.statusSoonFg;
      case DsStatus.working:
        return AppColors.statusWorkingFg;
      case DsStatus.done:
        return AppColors.statusDoneFg;
    }
  }
}
