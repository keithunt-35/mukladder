import 'package:flutter/material.dart';

/// Brand and semantic colours. Screens should prefer `Theme.of(context)`
/// colours; use these only where the theme has no matching role.
abstract final class AppColors {
  /// Makerere tennis green: the single seed colour for the whole theme.
  static const brand = Color(0xFF0B5D3B);

  /// Deeper green used for the end of the hero gradient.
  static const brandDeep = Color(0xFF174B39);

  /// Ball-lime accent. Use sparingly, for one highlight per screen.
  static const accent = Color(0xFFD8F06A);

  /// Warm off-white page background in light mode.
  static const surfaceLight = Color(0xFFF5F7F2);

  /// Primary text on [surfaceLight].
  static const inkLight = Color(0xFF17362A);

  /// Warning tone (amber) for "waiting for you" style statuses.
  static const warningLight = Color(0xFFFCE8B2);
  static const onWarningLight = Color(0xFF5C4300);
  static const warningDark = Color(0xFF5C4300);
  static const onWarningDark = Color(0xFFFCE8B2);

  /// Podium colours for the top three positions.
  static const gold = Color(0xFFE9C46A);
  static const silver = Color(0xFFC9CED6);
  static const bronze = Color(0xFFD4A373);
}

/// Spacing scale. Use only these values for padding, gaps and margins.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// Horizontal page padding for top-level screens.
  static const double page = lg;
}

/// Corner radii. Chips < controls < cards < hero surfaces.
abstract final class AppRadii {
  static const double chip = 8;
  static const double control = 12;
  static const double card = 16;
  static const double hero = 24;

  static final BorderRadius chipRadius = BorderRadius.circular(chip);
  static final BorderRadius controlRadius = BorderRadius.circular(control);
  static final BorderRadius cardRadius = BorderRadius.circular(card);
  static final BorderRadius heroRadius = BorderRadius.circular(hero);
}
