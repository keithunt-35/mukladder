import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mukladder/app/localization/app_locale.dart';
import 'package:mukladder/l10n/generated/app_localizations.dart';

Map<String, dynamic> _arb(String code) =>
    jsonDecode(File('lib/l10n/app_$code.arb').readAsStringSync())
        as Map<String, dynamic>;

Widget _app(Locale locale, Widget child) => MaterialApp(
  locale: locale,
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [
    ...AppLocalizations.localizationsDelegates,
    ...fallbackLocalizationDelegates,
  ],
  home: child,
);

void main() {
  test('every English string has a Swahili and Luganda translation', () {
    final keys = _arb('en').keys.where((k) => !k.startsWith('@')).toSet();
    for (final code in ['sw', 'lg']) {
      final translated = _arb(code).keys.where((k) => !k.startsWith('@'));
      expect(translated.toSet(), keys, reason: 'app_$code.arb');
    }
  });

  test('the language picker offers every supported language', () {
    expect(
      appLanguages.map((l) => l.$1.languageCode).toSet(),
      AppLocalizations.supportedLocales.map((l) => l.languageCode).toSet(),
    );
  });

  for (final (code, ladder) in [
    ('en', 'Ladder'),
    ('sw', 'Ngazi'),
    ('lg', 'Amadaala'),
  ]) {
    testWidgets('$code: app strings and Material strings both load', (
      tester,
    ) async {
      late MaterialLocalizations material;
      await tester.pumpWidget(
        _app(
          Locale(code),
          Builder(
            builder: (context) {
              material = MaterialLocalizations.of(context);
              return Scaffold(
                appBar: AppBar(
                  leading: const BackButton(),
                  title: Text(AppLocalizations.of(context).navLadder),
                ),
              );
            },
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text(ladder), findsOneWidget);
      // Luganda has no Material strings in Flutter, so it uses English.
      expect(material.okButtonLabel, isNotEmpty);
      if (code == 'lg') {
        expect(material.okButtonLabel, 'OK');
      }
      expect(find.byType(BackButton), findsOneWidget);
    });
  }
}
