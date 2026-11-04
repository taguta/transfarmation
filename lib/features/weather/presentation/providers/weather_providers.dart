import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/weather.dart';
import '../../../../core/geo/zimbabwe_provinces.dart';
import '../../../../core/providers/data_providers.dart';
import '../../../farm_records/presentation/providers/farm_record_providers.dart';

// ─── Weather Alerts ─────────────────────────────────
/// The province the farmer's own farm is in, from the farm's saved GPS position.
/// Null until a farm has a location, so weather is never shown for a place the
/// farmer did not choose.
final weatherRegionProvider = FutureProvider<String?>((ref) async {
  final farms = await ref.watch(farmListProvider.future);
  for (final f in farms) {
    final lat = f.latitude, lon = f.longitude;
    if (lat != null && lon != null) {
      final province = ZimbabweProvinces.nearest(lat, lon);
      if (province != null) return province;
    }
  }
  return null;
});

final weatherAlertsProvider = FutureProvider<List<WeatherAlert>>((ref) async {
  // Reference data arrives from the cloud after the screen first opens; reload when it does.
  ref.watch(syncTickProvider);
  final region = await ref.watch(weatherRegionProvider.future);
  if (region == null) return const [];
  final repo = ref.watch(weatherRepositoryImplProvider);
  return repo.getAlerts(region);
});

// ─── 7-Day Forecast ──────────────────────────────────
final weeklyForecastProvider = FutureProvider<List<WeatherForecast>>((ref) async {
  // Reference data arrives from the cloud after the screen first opens; reload when it does.
  ref.watch(syncTickProvider);
  final region = await ref.watch(weatherRegionProvider.future);
  if (region == null) return const [];
  final repo = ref.watch(weatherRepositoryImplProvider);
  return repo.getForecast(region);
});

// ─── Seasonal Calendar ───────────────────────────────
final seasonalCalendarProvider = Provider<List<SeasonalActivity>>((ref) {
  return const [
    // ─── Maize ───
    SeasonalActivity(id: 'sc-001', crop: 'Maize', activity: 'Land Preparation', description: 'Clear and plough fields. Apply basal lime if soil is acidic.', monthStart: 8, monthEnd: 10, regions: ['II', 'III', 'IV'], priority: 'critical'),
    SeasonalActivity(id: 'sc-002', crop: 'Maize', activity: 'Planting', description: 'Plant with first effective rains (>30mm). Apply Compound D at planting.', monthStart: 10, monthEnd: 12, regions: ['II', 'III', 'IV'], priority: 'critical'),
    SeasonalActivity(id: 'sc-003', crop: 'Maize', activity: 'Top Dressing', description: 'Apply AN at 4-6 weeks after emergence. Split application if possible.', monthStart: 11, monthEnd: 1, regions: ['II', 'III', 'IV'], priority: 'critical'),
    SeasonalActivity(id: 'sc-004', crop: 'Maize', activity: 'Weeding', description: 'First weeding at 2-3 weeks. Second at 5-6 weeks. Keep fields weed-free to knee height.', monthStart: 11, monthEnd: 1, regions: ['II', 'III', 'IV'], priority: 'critical'),
    SeasonalActivity(id: 'sc-005', crop: 'Maize', activity: 'Pest Scouting', description: 'Scout for Fall Armyworm weekly. Check 20 plants per field.', monthStart: 11, monthEnd: 2, regions: ['II', 'III', 'IV'], priority: 'critical'),
    SeasonalActivity(id: 'sc-006', crop: 'Maize', activity: 'Harvesting', description: 'Harvest when grain moisture is below 12.5%. Dry and shell promptly.', monthStart: 4, monthEnd: 6, regions: ['II', 'III', 'IV'], priority: 'critical'),

    // ─── Tobacco ───
    SeasonalActivity(id: 'sc-010', crop: 'Tobacco', activity: 'Seedbed', description: 'Prepare and fumigate seedbeds. Sow seed on sterilized beds.', monthStart: 7, monthEnd: 8, regions: ['I', 'II'], priority: 'critical'),
    SeasonalActivity(id: 'sc-011', crop: 'Tobacco', activity: 'Transplanting', description: 'Transplant seedlings at 8-10cm height. Apply basal fertilizer.', monthStart: 9, monthEnd: 11, regions: ['I', 'II'], priority: 'critical'),
    SeasonalActivity(id: 'sc-012', crop: 'Tobacco', activity: 'Curing & Sale', description: 'Sequential reaping and curing. Prepare bales for sale at auction floors.', monthStart: 1, monthEnd: 5, regions: ['I', 'II'], priority: 'critical'),
    // Added from the Principal's brief (topping, priming, grading). Draft content: have an
    // AGRITEX officer or agronomist review the timings and wording before pilot use.
    SeasonalActivity(id: 'sc-013', crop: 'Tobacco', activity: 'Topping & Suckering', description: 'Top plants when about half show flower buttons, then keep suckers under control. Confirm timing with your extension officer.', monthStart: 12, monthEnd: 2, regions: ['I', 'II'], priority: 'critical'),
    SeasonalActivity(id: 'sc-014', crop: 'Tobacco', activity: 'Reaping (Priming)', description: 'Reap ripe leaves in stages from the bottom of the plant. Cure each batch before the next is reaped.', monthStart: 1, monthEnd: 3, regions: ['I', 'II'], priority: 'critical'),
    SeasonalActivity(id: 'sc-015', crop: 'Tobacco', activity: 'Grading & Baling', description: 'Grade cured leaf by quality, tie into bundles and prepare bales for the auction floor or your contractor.', monthStart: 3, monthEnd: 4, regions: ['I', 'II'], priority: 'critical'),

    // ─── Tomatoes (cool-season crop). Draft content: have an agronomist review the timings. ───
    SeasonalActivity(id: 'sc-050', crop: 'Tomatoes', activity: 'Nursery', description: 'Raise seedlings in a clean nursery bed or trays. Harden them before transplanting.', monthStart: 2, monthEnd: 3, regions: ['I', 'II', 'III'], priority: 'critical'),
    SeasonalActivity(id: 'sc-051', crop: 'Tomatoes', activity: 'Transplanting', description: 'Transplant sturdy seedlings onto well-prepared beds and water straight away. Plan stakes or trellis.', monthStart: 3, monthEnd: 4, regions: ['I', 'II', 'III'], priority: 'critical'),
    SeasonalActivity(id: 'sc-052', crop: 'Tomatoes', activity: 'Flowering & Fruit Set', description: 'Water evenly. Scout weekly for blight and bollworm and remove badly diseased leaves.', monthStart: 5, monthEnd: 6, regions: ['I', 'II', 'III'], priority: 'recommended'),
    SeasonalActivity(id: 'sc-053', crop: 'Tomatoes', activity: 'Harvesting', description: 'Pick as fruit colours. Handle gently, grade by size and keep shaded and cool until sale.', monthStart: 6, monthEnd: 9, regions: ['I', 'II', 'III'], priority: 'critical'),

    // ─── Soya Beans ───
    SeasonalActivity(id: 'sc-020', crop: 'Soya Beans', activity: 'Planting', description: 'Plant November-mid December. Inoculate seed with Rhizobium. Apply basal fertilizer.', monthStart: 11, monthEnd: 12, regions: ['II', 'III'], priority: 'critical'),
    SeasonalActivity(id: 'sc-021', crop: 'Soya Beans', activity: 'Harvesting', description: 'Harvest when 90% pods are dry. Cut and windrow before combining.', monthStart: 4, monthEnd: 5, regions: ['II', 'III'], priority: 'critical'),

    // ─── Cattle ───
    SeasonalActivity(id: 'sc-030', crop: 'Cattle', activity: 'Vaccination', description: 'Annual anthrax and blackleg vaccination. Brucellosis for heifers 4-8 months.', monthStart: 8, monthEnd: 9, regions: ['I', 'II', 'III', 'IV', 'V'], priority: 'critical'),
    SeasonalActivity(id: 'sc-031', crop: 'Cattle', activity: 'Dipping Intensify', description: 'Increase dipping frequency to every 7-14 days during wet season. Theileriosis peak.', monthStart: 10, monthEnd: 3, regions: ['I', 'II', 'III', 'IV', 'V'], priority: 'critical'),
    SeasonalActivity(id: 'sc-032', crop: 'Cattle', activity: 'Supplementary Feeding', description: 'Dry season feeding: provide hay, crop residues, mineral licks, and protein supplements.', monthStart: 5, monthEnd: 9, regions: ['III', 'IV', 'V'], priority: 'recommended'),

    // ─── Poultry ───
    SeasonalActivity(id: 'sc-040', crop: 'Poultry', activity: 'Newcastle Vaccine', description: 'Administer Lasota vaccine in drinking water. Repeat every 3 months.', monthStart: 1, monthEnd: 12, regions: ['I', 'II', 'III', 'IV', 'V'], priority: 'critical'),
  ];
});

// ─── Current month filter ───────────────────────────
final currentMonthActivitiesProvider = Provider<List<SeasonalActivity>>((ref) {
  final activities = ref.watch(seasonalCalendarProvider);
  final currentMonth = DateTime.now().month;
  return activities.where((a) {
    if (a.monthStart <= a.monthEnd) {
      return currentMonth >= a.monthStart && currentMonth <= a.monthEnd;
    } else {
      return currentMonth >= a.monthStart || currentMonth <= a.monthEnd;
    }
  }).toList();
});
