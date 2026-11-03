import 'package:flutter_test/flutter_test.dart';
import 'package:transfarmation/core/i18n/app_strings.dart';

void main() {
  test('a translated language has every English key, and no stray ones', () {
    for (final l in [AppLanguage.sn, AppLanguage.nd]) {
      final table = AppStrings.table(l);
      if (table.isEmpty) continue; // not released yet
      expect(table.keys.toSet(), AppStrings.en.keys.toSet(), reason: '${l.label} keys differ from English');
    }
  });

  test('placeholders like {n} survive translation', () {
    final holders = RegExp(r'\{[a-z]+\}');
    for (final l in [AppLanguage.sn, AppLanguage.nd]) {
      for (final e in AppStrings.table(l).entries) {
        final english = holders.allMatches(AppStrings.en[e.key] ?? '').map((m) => m.group(0)).toSet();
        final translated = holders.allMatches(e.value).map((m) => m.group(0)).toSet();
        expect(translated, english, reason: '${l.label} "${e.key}"');
      }
    }
  });

  test('a language with no entries is not offered, and falls back to English', () {
    if (AppStrings.sn.isEmpty) expect(AppStrings.isAvailable(AppLanguage.sn), isFalse);
    expect(AppStrings.tr(AppLanguage.sn, 'today.title').isNotEmpty, isTrue);
    expect(AppStrings.tr(AppLanguage.en, 'missing.key'), 'missing.key');
  });
}
