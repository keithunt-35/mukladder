// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get navLadder => 'Ladder';

  @override
  String get navProfile => 'Profile';

  @override
  String get navChallenges => 'Challenges';

  @override
  String get navAlerts => 'Alerts';

  @override
  String get offlineBanner =>
      'You\'re offline. You can browse saved data; changes sync when you reconnect.';

  @override
  String get signOut => 'Sign out';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'Phone language';

  @override
  String get languageDraftNote =>
      'Kiswahili and Luganda cover the main menus and are being reviewed by native speakers.';
}
