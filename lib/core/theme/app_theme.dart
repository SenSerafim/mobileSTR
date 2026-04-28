import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';

/// Material 3 theme factories built from Доктор Строй design tokens.
///
/// No `ColorScheme.fromSeed` — the whole palette is declared explicitly so
/// yellow / black / grey are never re-tinted by Material's seed generator.
class AppTheme {
  const AppTheme._();

  /// Brandbook minimum tappable target.
  static const double _minTappable = 48;

  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.yellow,
      onPrimary: AppColors.black,
      primaryContainer: AppColors.yellowWash,
      onPrimaryContainer: AppColors.black,
      secondary: AppColors.black,
      onSecondary: AppColors.white,
      secondaryContainer: AppColors.cloud,
      onSecondaryContainer: AppColors.black,
      tertiary: AppColors.blue,
      onTertiary: AppColors.white,
      error: AppColors.danger,
      onError: AppColors.white,
      errorContainer: AppColors.dangerBg,
      onErrorContainer: AppColors.danger,
      surface: AppColors.white,
      onSurface: AppColors.black,
      surfaceContainerLowest: AppColors.white,
      surfaceContainerLow: AppColors.pageBg,
      surfaceContainer: AppColors.pageBg,
      surfaceContainerHigh: AppColors.cloud,
      surfaceContainerHighest: AppColors.mist,
      onSurfaceVariant: AppColors.darkGrey,
      outline: AppColors.mist,
      outlineVariant: AppColors.cloud,
      scrim: AppColors.scrim,
      shadow: AppColors.black,
      inverseSurface: AppColors.black,
      onInverseSurface: AppColors.white,
      inversePrimary: AppColors.yellow,
    );

    return _buildTheme(
      scheme: scheme,
      brightness: Brightness.light,
      pageBg: AppColors.pageBg,
      cardBg: AppColors.white,
      textColor: AppColors.black,
      secondaryText: AppColors.darkGrey,
      border: AppColors.mist,
      divider: AppColors.cloud,
      colorsExt: AppColorsExt.light(),
      systemUiOverlay: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: AppColors.pageBg,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
    );
  }

  static ThemeData dark() {
    const darkPage = Color(0xFF0D0D0D);
    const darkCard = AppColors.graphite;
    const darkElevated = Color(0xFF242424);
    const darkBorder = Color(0xFF2A2A2A);

    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AppColors.yellow,
      onPrimary: AppColors.black,
      primaryContainer: Color(0xFF3A3812),
      onPrimaryContainer: AppColors.yellow,
      secondary: AppColors.white,
      onSecondary: AppColors.black,
      secondaryContainer: darkElevated,
      onSecondaryContainer: AppColors.white,
      tertiary: AppColors.blue,
      onTertiary: AppColors.black,
      error: AppColors.danger,
      onError: AppColors.white,
      errorContainer: Color(0xFF3A1214),
      onErrorContainer: AppColors.dangerBg,
      surface: darkCard,
      onSurface: AppColors.white,
      surfaceContainerLowest: darkPage,
      surfaceContainerLow: darkCard,
      surfaceContainer: darkCard,
      surfaceContainerHigh: darkElevated,
      surfaceContainerHighest: Color(0xFF2F2F2F),
      onSurfaceVariant: AppColors.mist,
      outline: darkBorder,
      outlineVariant: Color(0xFF1F1F1F),
      scrim: AppColors.scrim,
      shadow: AppColors.black,
      inverseSurface: AppColors.white,
      onInverseSurface: AppColors.black,
      inversePrimary: AppColors.yellowDark,
    );

    return _buildTheme(
      scheme: scheme,
      brightness: Brightness.dark,
      pageBg: darkPage,
      cardBg: darkCard,
      textColor: AppColors.white,
      secondaryText: AppColors.mist,
      border: darkBorder,
      divider: darkBorder,
      colorsExt: AppColorsExt.dark(),
      systemUiOverlay: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: darkPage,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme scheme,
    required Brightness brightness,
    required Color pageBg,
    required Color cardBg,
    required Color textColor,
    required Color secondaryText,
    required Color border,
    required Color divider,
    required AppColorsExt colorsExt,
    required SystemUiOverlayStyle systemUiOverlay,
  }) {
    final textTheme = AppTypography.textTheme(color: textColor);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: pageBg,
      canvasColor: pageBg,
      textTheme: textTheme,
      extensions: [colorsExt],
      splashFactory: InkSparkle.splashFactory,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: ZoomPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: pageBg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: textColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: systemUiOverlay,
        titleTextStyle: AppTypography.headingMD.copyWith(color: textColor),
        iconTheme: IconThemeData(color: textColor, size: 24),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(0, _minTappable),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.sm,
          ),
          shape: RoundedRectangleBorder(borderRadius: AppRadii.borderFull),
          backgroundColor: AppColors.yellow,
          foregroundColor: AppColors.black,
          disabledBackgroundColor: AppColors.mist,
          disabledForegroundColor: AppColors.darkGrey,
          textStyle: AppTypography.headingSM,
          elevation: 0,
          shadowColor: Colors.transparent,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, _minTappable),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.sm,
          ),
          shape: RoundedRectangleBorder(borderRadius: AppRadii.borderFull),
          side: BorderSide(color: textColor, width: 1.5),
          foregroundColor: textColor,
          textStyle: AppTypography.headingSM,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(0, _minTappable),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          shape: RoundedRectangleBorder(borderRadius: AppRadii.borderMd),
          foregroundColor: textColor,
          textStyle: AppTypography.headingSM,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, _minTappable),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.sm,
          ),
          shape: RoundedRectangleBorder(borderRadius: AppRadii.borderFull),
          backgroundColor: AppColors.black,
          foregroundColor: AppColors.white,
          textStyle: AppTypography.headingSM,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(_minTappable, _minTappable),
          foregroundColor: textColor,
          shape: const CircleBorder(),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardBg,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
        constraints: const BoxConstraints(minHeight: _minTappable),
        border: OutlineInputBorder(
          borderRadius: AppRadii.borderMd,
          borderSide: BorderSide(color: border, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadii.borderMd,
          borderSide: BorderSide(color: border, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadii.borderMd,
          borderSide: BorderSide(color: textColor, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: AppRadii.borderMd,
          borderSide: const BorderSide(color: AppColors.danger, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: AppRadii.borderMd,
          borderSide: const BorderSide(color: AppColors.danger, width: 2),
        ),
        labelStyle: AppTypography.bodySM.copyWith(color: secondaryText),
        hintStyle: AppTypography.bodyMD.copyWith(color: secondaryText),
        helperStyle: AppTypography.caption.copyWith(color: secondaryText),
        errorStyle: AppTypography.caption.copyWith(color: AppColors.danger),
      ),
      cardTheme: CardThemeData(
        color: cardBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.borderLg,
          side: BorderSide(color: border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.borderXl),
        titleTextStyle: AppTypography.headingLG.copyWith(color: textColor),
        contentTextStyle: AppTypography.bodyMD.copyWith(color: secondaryText),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalElevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.xl2),
          ),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: cardBg,
        selectedItemColor: textColor,
        unselectedItemColor: secondaryText,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedLabelStyle: AppTypography.caption,
        unselectedLabelStyle: AppTypography.caption,
        showUnselectedLabels: true,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.yellow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          return AppTypography.caption.copyWith(
            color: states.contains(WidgetState.selected)
                ? textColor
                : secondaryText,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          return IconThemeData(
            color: states.contains(WidgetState.selected)
                ? textColor
                : secondaryText,
            size: 24,
          );
        }),
        elevation: 0,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: cardBg,
        selectedColor: AppColors.yellow,
        disabledColor: AppColors.mist,
        labelStyle: AppTypography.bodySM.copyWith(color: textColor),
        secondaryLabelStyle: AppTypography.bodySM.copyWith(color: textColor),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.borderFull,
          side: BorderSide(color: border),
        ),
        side: BorderSide(color: border),
      ),
      dividerTheme: DividerThemeData(color: divider, space: 1, thickness: 1),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.black,
        contentTextStyle: AppTypography.bodyMD.copyWith(color: AppColors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.borderLg),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.yellow,
        linearTrackColor: AppColors.mist,
        circularTrackColor: AppColors.mist,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return AppColors.black;
          return AppColors.white;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return AppColors.yellow;
          return AppColors.mist;
        }),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return AppColors.yellow;
          return AppColors.white;
        }),
        checkColor: WidgetStateProperty.all(AppColors.black),
        shape: RoundedRectangleBorder(borderRadius: AppRadii.borderSm),
        side: BorderSide(color: border, width: 1.5),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return AppColors.black;
          return border;
        }),
      ),
    );
  }
}
