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
    testWidgets('$code: app strings load and Material widgets still work', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          Locale(code),
          Builder(
            builder: (context) => Scaffold(
              appBar: AppBar(
                title: Text(AppLocalizations.of(context).navLadder),
              ),
              body: Center(
                child: TextButton(
                  onPressed: () => showDatePicker(
                    context: context,
                    firstDate: DateTime(2026),
                    lastDate: DateTime(2027),
                  ),
                  child: const Text('pick'),
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text(ladder), findsOneWidget);
      await tester.tap(find.text('pick'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(DatePickerDialog), findsOneWidget);
    });
  }
}
