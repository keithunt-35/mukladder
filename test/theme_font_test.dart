import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mukladder/app/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('light and dark themes use the bundled Inter font', () {
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      expect(theme.textTheme.bodyMedium?.fontFamily, 'Inter');
      expect(theme.textTheme.headlineSmall?.fontFamily, 'Inter');
    }
  });

  test('Inter font files and licence are bundled', () async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final assets = manifest.listAssets();
    for (final weight in [
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
    ]) {
      expect(assets, contains('assets/fonts/inter/Inter-$weight.ttf'));
    }
    final licence = await rootBundle.loadString('assets/fonts/inter/OFL.txt');
    expect(licence, contains('SIL Open Font License'));
  });
}
