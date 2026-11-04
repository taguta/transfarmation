import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Things the app must never say or do, because they are not true. Each one was
/// found in the 2026-11-04 implementation audit. If a feature is really built
/// later, remove its line here in the same change.
const _forbidden = <String, String>{
  'Smart Escrow': 'No escrow exists; do not claim funds are locked.',
  'AI Virtual Agronomist': 'There is no AI agronomist.',
  'Simulate AI': 'Replies must come from real people or real logic, never be faked.',
  'Simulate Dr. Chipo': 'Replies must not be faked.',
  'Transfarmation AI': 'There is no AI assistant; do not present canned text as one.',
  'Simulated thresholds': 'A fixed marker must not be drawn as if it were real.',
  'counter-offers': 'There is no offer mechanism.',
  'transfarmation.app/verify': 'That page does not exist.',
  '145 GDD': 'Hard-coded agronomy figures must not be shown to every farmer.',
  '80% Risk': 'Hard-coded disease risk must not be shown to every farmer.',
  'GIS Map': 'The farm map drew invented polygons.',
  '_GisFarmPainter': 'The farm map drew invented polygons.',
  'Consistent Saver Badge': 'A badge shown to everyone, earned by no one.',
  'New Tractor Deposit': 'An invented savings goal shown to every farmer.',
  'Verified User': 'Signing in does not verify anyone.',
  'Guaranteed market': 'A listed contract is not a guarantee.',
  'Looks bankable': 'Bankable is a claim for a lender to make, not the app.',
  'Plan Your Bank Accepts': 'No bank has accepted anything yet.',
  'verified history': 'Records are the farmer own entries, not verified.',
  'live market prices': 'Prices are dated announcements, not live.',
  'Real-time commodity prices': 'Prices are dated announcements, not real time.',
};

void main() {
  final files = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();

  test('lib has source files to check', () {
    expect(files, isNotEmpty);
  });

  for (final entry in _forbidden.entries) {
    test('no "${entry.key}" in the app: ${entry.value}', () {
      final hits = [
        for (final f in files)
          if (f.readAsStringSync().contains(entry.key)) f.path,
      ];
      expect(hits, isEmpty, reason: entry.value);
    });
  }

  test('invented partner names appear only in the guest demo seeder', () {
    final hits = [
      for (final f in files)
        if (!f.path.replaceAll('\\', '/').endsWith('core/database/data_seeder.dart') &&
            f.readAsStringSync().contains('AgriFinance ZW'))
          f.path,
    ];
    expect(hits, isEmpty);
  });
}
