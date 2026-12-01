import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Languages offered in the profile. Names are shown in their own language.
const appLanguages = <(Locale, String)>[
  (Locale('en'), 'English'),
  (Locale('sw'), 'Kiswahili'),
  (Locale('lg'), 'Luganda'),
];

const _preferenceKey = 'appLocale';

/// The chosen app language, or null to follow the phone.
class AppLocaleController extends Notifier<Locale?> {
  @override
  Locale? build() {
    _load();
    return null;
  }

  Future<void> _load() async {
    try {
      final code = (await SharedPreferences.getInstance()).getString(
        _preferenceKey,
      );
      if (code != null && appLanguages.any((l) => l.$1.languageCode == code)) {
        state = Locale(code);
      }
    } on Object catch (error) {
      debugPrint('Could not load the language setting: $error');
    }
  }

  Future<void> select(Locale? locale) async {
    state = locale;
    try {
      final preferences = await SharedPreferences.getInstance();
      if (locale == null) {
        await preferences.remove(_preferenceKey);
      } else {
        await preferences.setString(_preferenceKey, locale.languageCode);
      }
    } on Object catch (error) {
      debugPrint('Could not save the language setting: $error');
    }
  }
}

final appLocaleProvider = NotifierProvider<AppLocaleController, Locale?>(
  AppLocaleController.new,
);

/// Flutter ships Material and Cupertino strings for Swahili but not for
/// Luganda. For languages it lacks, these delegates fall back to English
/// so dialogs, date pickers and tooltips still work.
class _FallbackMaterialDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const _FallbackMaterialDelegate();

  @override
  bool isSupported(Locale locale) =>
      !GlobalMaterialLocalizations.delegate.isSupported(locale);

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      GlobalMaterialLocalizations.delegate.load(const Locale('en'));

  @override
  bool shouldReload(_FallbackMaterialDelegate old) => false;
}

class _FallbackCupertinoDelegate
    extends LocalizationsDelegate<CupertinoLocalizations> {
  const _FallbackCupertinoDelegate();

  @override
  bool isSupported(Locale locale) =>
      !GlobalCupertinoLocalizations.delegate.isSupported(locale);

  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      GlobalCupertinoLocalizations.delegate.load(const Locale('en'));

  @override
  bool shouldReload(_FallbackCupertinoDelegate old) => false;
}

class _FallbackWidgetsDelegate
    extends LocalizationsDelegate<WidgetsLocalizations> {
  const _FallbackWidgetsDelegate();

  @override
  bool isSupported(Locale locale) =>
      !GlobalWidgetsLocalizations.delegate.isSupported(locale);

  @override
  Future<WidgetsLocalizations> load(Locale locale) =>
      GlobalWidgetsLocalizations.delegate.load(const Locale('en'));

  @override
  bool shouldReload(_FallbackWidgetsDelegate old) => false;
}

const fallbackLocalizationDelegates = <LocalizationsDelegate<Object?>>[
  _FallbackMaterialDelegate(),
  _FallbackCupertinoDelegate(),
  _FallbackWidgetsDelegate(),
];
