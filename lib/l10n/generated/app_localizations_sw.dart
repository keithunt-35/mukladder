// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Swahili (`sw`).
class AppLocalizationsSw extends AppLocalizations {
  AppLocalizationsSw([String locale = 'sw']) : super(locale);

  @override
  String get navLadder => 'Ngazi';

  @override
  String get navProfile => 'Wasifu';

  @override
  String get navChallenges => 'Changamoto';

  @override
  String get navAlerts => 'Arifa';

  @override
  String get offlineBanner =>
      'Huna mtandao. Unaweza kuona data iliyohifadhiwa; mabadiliko yatasawazishwa utakapounganishwa tena.';

  @override
  String get signOut => 'Toka';

  @override
  String get language => 'Lugha';

  @override
  String get languageSystem => 'Lugha ya simu';

  @override
  String get languageDraftNote =>
      'Kiswahili na Luganda zinahusu menyu kuu na zinakaguliwa na wazungumzaji asilia.';
}
