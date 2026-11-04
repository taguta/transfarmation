import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transfarmation/features/farm_records/domain/entities/farm.dart';
import 'package:transfarmation/features/farm_records/presentation/providers/farm_record_providers.dart';
import 'package:transfarmation/features/weather/presentation/providers/weather_providers.dart';

Farm _farm({double? lat, double? lon}) => Farm(
  id: 'f',
  name: 'Test Farm',
  farmerId: 'u',
  totalHectares: 2,
  region: 'II',
  soilType: '',
  waterSource: 'rainfed',
  address: '',
  latitude: lat,
  longitude: lon,
);

Future<String?> _regionFor(List<Farm> farms) async {
  final c = ProviderContainer(overrides: [farmListProvider.overrideWith((ref) async => farms)]);
  addTearDown(c.dispose);
  return c.read(weatherRegionProvider.future);
}

void main() {
  group('weather follows the farmer\'s own farm', () {
    test('a farm with a saved location gives its province', () async {
      expect(await _regionFor([_farm(lat: -17.4, lon: 32.2)]), 'Mashonaland East');
      expect(await _regionFor([_farm(lat: -16.8, lon: 29.7)]), 'Mashonaland West');
    });

    test('no farm, or a farm with no location, gives no region (never a default province)', () async {
      expect(await _regionFor(const []), isNull);
      expect(await _regionFor([_farm()]), isNull);
    });

    test('a position outside Zimbabwe gives no region', () async {
      expect(await _regionFor([_farm(lat: -26.2, lon: 28.0)]), isNull);
    });

    test('the first farm that has a usable location is used', () async {
      expect(await _regionFor([_farm(), _farm(lat: -20.15, lon: 28.58)]), 'Bulawayo');
    });
  });

  group('crop calendar', () {
    final c = ProviderContainer();
    tearDownAll(c.dispose);
    final cal = c.read(seasonalCalendarProvider);

    test('tobacco has the full set of stages the Principal asked for', () {
      final stages = cal.where((a) => a.crop == 'Tobacco').map((a) => a.activity).toList();
      expect(stages, containsAll(['Seedbed', 'Transplanting', 'Topping & Suckering', 'Reaping (Priming)', 'Grading & Baling', 'Curing & Sale']));
    });

    test('tomatoes have a calendar', () {
      final stages = cal.where((a) => a.crop == 'Tomatoes').map((a) => a.activity).toList();
      expect(stages, containsAll(['Nursery', 'Transplanting', 'Flowering & Fruit Set', 'Harvesting']));
    });

    test('every entry has a valid month range and a unique id', () {
      expect(cal.map((a) => a.id).toSet().length, cal.length);
      for (final a in cal) {
        expect(a.monthStart, inInclusiveRange(1, 12), reason: a.id);
        expect(a.monthEnd, inInclusiveRange(1, 12), reason: a.id);
      }
    });
  });
}
