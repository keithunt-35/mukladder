import 'package:flutter/material.dart';

/// Brand and semantic colours. Screens should prefer `Theme.of(context)`
/// colours; use these only where the theme has no matching role.
abstract final class AppColors {
  /// Makerere tennis green: the single seed colour for the whole theme.
  static const brand = Color(0xFF0B5D3B);

  /// Deeper green used for the end of hero gradients.
  static const brandDeep = Color(0xFF063D27);

  /// Brighter green used for the start of hero gradients and charts.
  static const brandBright = Color(0xFF13814F);

  /// Ball-lime accent. Use sparingly, for one highlight per screen.
  static const accent = Color(0xFFD8F06A);

  /// Text and icons placed on [accent].
  static const onAccent = Color(0xFF263000);

  /// Cool off-white page background in light mode.
  static const surfaceLight = Color(0xFFF3F6F4);

  /// Page background in dark mode.
  static const surfaceDark = Color(0xFF0C1310);

  /// Card background in dark mode, one step above [surfaceDark].
  static const cardDark = Color(0xFF141E19);

  /// Primary text on [surfaceLight].
  static const inkLight = Color(0xFF10241B);

  /// Secondary text on [surfaceLight] (4.5:1 contrast or better).
  static const inkMutedLight = Color(0xFF52635A);

  /// Hairline borders on light surfaces.
  static const hairlineLight = Color(0xFFE1E7E3);

  /// Warning tone (amber) for "waiting for you" style statuses.
  static const warningLight = Color(0xFFFCEBC0);
  static const onWarningLight = Color(0xFF5C4300);
  static const warningDark = Color(0xFF4A3A0C);
  static const onWarningDark = Color(0xFFFCE8B2);

  /// Podium colours for the top three positions.
  static const gold = Color(0xFFF2C94C);
  static const silver = Color(0xFFCDD3DB);
  static const bronze = Color(0xFFDDA574);
}

/// Spacing scale (4-point grid). Use only these values for padding, gaps
/// and margins.
abstract final class AppSpacing {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;

  /// Horizontal page padding for top-level screens.
  static const double page = 20;

  /// Vertical gap between the sections of a screen.
  static const double section = 28;
}

/// Corner radii. Chips < controls < cards < hero surfaces.
abstract final class AppRadii {
  static const double chip = 8;
  static const double control = 14;
  static const double card = 20;
  static const double hero = 28;

  static final BorderRadius chipRadius = BorderRadius.circular(chip);
  static final BorderRadius controlRadius = BorderRadius.circular(control);
  static final BorderRadius cardRadius = BorderRadius.circular(card);
  static final BorderRadius heroRadius = BorderRadius.circular(hero);
  static final BorderRadius pillRadius = BorderRadius.circular(999);
}

/// Shadows. The UI is mostly flat; shadows mark the one or two surfaces
/// that sit above the page (hero cards, floating sheets).
abstract final class AppShadows {
  static List<BoxShadow> raised(Color tint) => [
    BoxShadow(
      color: tint.withValues(alpha: 0.18),
      blurRadius: 24,
      offset: const Offset(0, 12),
    ),
    BoxShadow(
      color: tint.withValues(alpha: 0.08),
      blurRadius: 4,
      offset: const Offset(0, 2),
    ),
  ];

  static const List<BoxShadow> soft = [
    BoxShadow(color: Color(0x0F10241B), blurRadius: 16, offset: Offset(0, 6)),
  ];
}

/// Durations and curves for motion. Short and calm: motion explains a
/// change, it does not decorate.
abstract final class AppMotion {
  static const fast = Duration(milliseconds: 150);
  static const medium = Duration(milliseconds: 250);
  static const slow = Duration(milliseconds: 400);
  static const Curve standard = Curves.easeOutCubic;
}
