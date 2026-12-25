import 'package:flutter/material.dart';

import 'app_tokens.dart';

/// Builds the MUKLadder light and dark themes from the shared tokens.
///
/// Principles (ADR-024): one brand green, neutral cool surfaces, flat cards
/// separated by hairlines rather than shadows, a clear Inter type scale with
/// tabular figures for positions and scores, and 48 dp minimum touch
/// targets.
abstract final class AppTheme {
  /// Bundled Inter (SIL OFL 1.1); see assets/fonts/inter/OFL.txt.
  static const fontFamily = 'Inter';

  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  static ColorScheme _colors(Brightness brightness) {
    final base = ColorScheme.fromSeed(
      seedColor: AppColors.brand,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    );
    if (brightness == Brightness.dark) {
      return base.copyWith(
        surface: AppColors.surfaceDark,
        surfaceContainerLowest: AppColors.cardDark,
        surfaceContainerLow: const Color(0xFF17221D),
        surfaceContainer: const Color(0xFF1B2722),
        surfaceContainerHigh: const Color(0xFF212E28),
        surfaceContainerHighest: const Color(0xFF28362F),
        outlineVariant: const Color(0xFF2A3832),
        tertiary: AppColors.accent,
        onTertiary: AppColors.onAccent,
      );
    }
    return base.copyWith(
      primary: AppColors.brand,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFD3EEDC),
      onPrimaryContainer: const Color(0xFF04311F),
      secondaryContainer: const Color(0xFFE3EEE7),
      onSecondaryContainer: const Color(0xFF1D3A2C),
      tertiary: const Color(0xFF5B6B00),
      tertiaryContainer: AppColors.accent,
      onTertiaryContainer: AppColors.onAccent,
      surface: AppColors.surfaceLight,
      onSurface: AppColors.inkLight,
      onSurfaceVariant: AppColors.inkMutedLight,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: const Color(0xFFF8FAF8),
      surfaceContainer: const Color(0xFFEEF2EF),
      surfaceContainerHigh: const Color(0xFFE8EDEA),
      surfaceContainerHighest: const Color(0xFFE1E7E3),
      outline: const Color(0xFF8A9A91),
      outlineVariant: AppColors.hairlineLight,
    );
  }

  static TextTheme _text(ColorScheme colors) {
    const tabular = [FontFeature.tabularFigures()];
    TextStyle style(
      double size,
      FontWeight weight, {
      double height = 1.3,
      double spacing = 0,
      List<FontFeature>? features,
    }) => TextStyle(
      fontFamily: fontFamily,
      fontSize: size,
      fontWeight: weight,
      height: height,
      letterSpacing: spacing,
      fontFeatures: features,
    );
    return TextTheme(
      displayLarge: style(48, FontWeight.w800, height: 1.1, spacing: -1.5),
      displayMedium: style(40, FontWeight.w800, height: 1.1, spacing: -1.2),
      displaySmall: style(34, FontWeight.w800, height: 1.15, spacing: -1),
      headlineLarge: style(30, FontWeight.w800, height: 1.2, spacing: -0.8),
      headlineMedium: style(26, FontWeight.w800, height: 1.2, spacing: -0.6),
      headlineSmall: style(22, FontWeight.w700, height: 1.25, spacing: -0.4),
      titleLarge: style(19, FontWeight.w700, height: 1.3, spacing: -0.2),
      titleMedium: style(16, FontWeight.w600, height: 1.35, spacing: -0.1),
      titleSmall: style(14, FontWeight.w600, height: 1.4),
      bodyLarge: style(16, FontWeight.w400, height: 1.5),
      bodyMedium: style(14.5, FontWeight.w400, height: 1.45),
      bodySmall: style(12.5, FontWeight.w400, height: 1.4),
      labelLarge: style(14.5, FontWeight.w600, height: 1.3),
      labelMedium: style(12.5, FontWeight.w600, height: 1.3, spacing: 0.1),
      labelSmall: style(
        11,
        FontWeight.w600,
        height: 1.3,
        spacing: 0.4,
        features: tabular,
      ),
    ).apply(bodyColor: colors.onSurface, displayColor: colors.onSurface);
  }

  static ThemeData _build(Brightness brightness) {
    final isLight = brightness == Brightness.light;
    final colors = _colors(brightness);
    final textTheme = _text(colors);
    final cardColor = colors.surfaceContainerLowest;
    final hairline = colors.outlineVariant;
    final fieldFill = isLight
        ? const Color(0xFFF1F4F2)
        : colors.surfaceContainerLow;
    final controlShape = RoundedRectangleBorder(
      borderRadius: AppRadii.controlRadius,
    );
    final buttonText = textTheme.labelLarge?.copyWith(
      fontWeight: FontWeight.w700,
      fontSize: 15,
    );
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: AppRadii.controlRadius,
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      brightness: brightness,
      colorScheme: colors,
      textTheme: textTheme,
      scaffoldBackgroundColor: colors.surface,
      canvasColor: colors.surface,
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: 64,
        titleSpacing: AppSpacing.page,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: cardColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.cardRadius,
          side: BorderSide(color: hairline),
        ),
      ),
      dividerTheme: DividerThemeData(color: hairline, space: 1, thickness: 1),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        minVerticalPadding: AppSpacing.md,
        iconColor: colors.onSurfaceVariant,
        titleTextStyle: textTheme.titleSmall?.copyWith(fontSize: 15),
        subtitleTextStyle: textTheme.bodySmall?.copyWith(
          color: colors.onSurfaceVariant,
          fontSize: 13,
        ),
        shape: RoundedRectangleBorder(borderRadius: AppRadii.controlRadius),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: fieldFill,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.lg,
        ),
        hintStyle: textTheme.bodyLarge?.copyWith(
          color: colors.onSurfaceVariant,
        ),
        labelStyle: textTheme.bodyLarge?.copyWith(
          color: colors.onSurfaceVariant,
        ),
        floatingLabelStyle: WidgetStateTextStyle.resolveWith(
          (states) => TextStyle(
            fontWeight: FontWeight.w600,
            color: states.contains(WidgetState.error)
                ? colors.error
                : states.contains(WidgetState.focused)
                ? colors.primary
                : colors.onSurfaceVariant,
          ),
        ),
        prefixIconColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.focused)
              ? colors.primary
              : colors.onSurfaceVariant,
        ),
        suffixIconColor: colors.onSurfaceVariant,
        border: border(Colors.transparent),
        enabledBorder: border(Colors.transparent),
        focusedBorder: border(colors.primary, 2),
        errorBorder: border(colors.error),
        focusedErrorBorder: border(colors.error, 2),
        disabledBorder: border(Colors.transparent),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: controlShape,
          textStyle: buttonText,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.md,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: controlShape,
          textStyle: buttonText,
          foregroundColor: colors.onSurface,
          side: BorderSide(color: colors.outlineVariant, width: 1.2),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.md,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: controlShape,
          textStyle: buttonText,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          minimumSize: const Size(0, 48),
          backgroundColor: fieldFill,
          foregroundColor: colors.onSurfaceVariant,
          selectedBackgroundColor: colors.primary,
          selectedForegroundColor: colors.onPrimary,
          side: BorderSide(color: hairline),
          shape: controlShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: AppRadii.pillRadius),
        side: BorderSide.none,
        backgroundColor: colors.surfaceContainer,
        labelStyle: textTheme.labelMedium,
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      badgeTheme: BadgeThemeData(
        backgroundColor: colors.error,
        textColor: colors.onError,
        textStyle: textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colors.primary,
        linearTrackColor: colors.surfaceContainerHigh,
        circularTrackColor: Colors.transparent,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        backgroundColor: colors.inverseSurface,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: colors.onInverseSurface,
        ),
        actionTextColor: isLight ? AppColors.accent : colors.primary,
        shape: controlShape,
        insetPadding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.md,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.heroRadius),
        titleTextStyle: textTheme.headlineSmall,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: colors.onSurfaceVariant,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: cardColor,
        dragHandleColor: colors.outline.withValues(alpha: 0.5),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.hero),
          ),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: colors.inverseSurface,
          borderRadius: AppRadii.chipRadius,
        ),
        textStyle: textTheme.bodySmall?.copyWith(
          color: colors.onInverseSurface,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: colors.primaryContainer,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: AppRadii.pillRadius,
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected)
                ? colors.onPrimaryContainer
                : colors.onSurfaceVariant,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: fontFamily,
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? colors.onSurface
                : colors.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
