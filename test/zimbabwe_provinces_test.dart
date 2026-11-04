import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:transfarmation/core/geo/zimbabwe_provinces.dart';

void main() {
  test('finds the province nearest to a farm', () {
    expect(ZimbabweProvinces.nearest(-17.83, 31.05), 'Harare');
    expect(ZimbabweProvinces.nearest(-20.15, 28.58), 'Bulawayo');
    // Mutoko, a tomato area in Mashonaland East.
    expect(ZimbabweProvinces.nearest(-17.4, 32.2), 'Mashonaland East');
    // Karoi, a tobacco area in Mashonaland West.
    expect(ZimbabweProvinces.nearest(-16.8, 29.7), 'Mashonaland West');
    expect(ZimbabweProvinces.nearest(-20.07, 30.83), 'Masvingo');
    // Mvurwi, the pilot's tobacco area, is in Mashonaland Central.
    expect(ZimbabweProvinces.nearest(-17.03, 30.85), 'Mashonaland Central');
    expect(ZimbabweProvinces.nearest(-18.97, 32.67), 'Manicaland');
  });

  test('a position outside Zimbabwe never picks a province', () {
    expect(ZimbabweProvinces.nearest(0, 0), isNull);
    expect(ZimbabweProvinces.nearest(-26.2, 28.0), isNull); // Johannesburg
    expect(ZimbabweProvinces.nearest(-1.29, 36.82), isNull); // Nairobi
  });

  test('every province has anchor towns, all inside Zimbabwe', () {
    expect(ZimbabweProvinces.anchors.keys.toSet(), ZimbabweProvinces.centres.keys.toSet());
    for (final e in ZimbabweProvinces.anchors.entries) {
      expect(e.value, isNotEmpty, reason: e.key);
      for (final t in e.value) {
        expect(ZimbabweProvinces.isInZimbabwe(t.lat, t.lon), isTrue, reason: e.key);
      }
    }
  });

  test('every province centre is inside the bounds', () {
    for (final e in ZimbabweProvinces.centres.entries) {
      expect(ZimbabweProvinces.isInZimbabwe(e.value.lat, e.value.lon), isTrue, reason: e.key);
    }
  });

  test('the centres match the ones the weather function uses', () {
    final ts = RegExp(r"'([A-Za-z ]+)': \{ lat: (-?[\d.]+), lon: (-?[\d.]+) \}");
    // Read the function source so the two lists cannot drift apart.
    final src = File('functions/src/weather.ts').readAsStringSync();
    final fromFunction = {
      for (final m in ts.allMatches(src))
        m.group(1)!: (double.parse(m.group(2)!), double.parse(m.group(3)!)),
    };
    expect(fromFunction.keys.toSet(), ZimbabweProvinces.centres.keys.toSet());
    for (final e in ZimbabweProvinces.centres.entries) {
      expect(fromFunction[e.key]!.$1, e.value.lat, reason: e.key);
      expect(fromFunction[e.key]!.$2, e.value.lon, reason: e.key);
    }
  });
}
