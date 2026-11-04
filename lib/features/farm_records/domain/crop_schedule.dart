/// What to do and roughly when, counted from the day a crop was planted (or
/// transplanted, for tobacco and tomatoes).
///
/// DRAFT CONTENT. The day counts below are typical ranges written for this app
/// and have not yet been reviewed by an agronomist. They must be reviewed
/// against AGRITEX guidance before farmers rely on them. The app tells the
/// farmer to confirm timing with their extension officer.
class CropStage {
  final String id;
  final String label;
  final String advice;

  /// Days after planting when this stage starts and ends.
  final int fromDay;
  final int toDay;

  const CropStage(this.id, this.label, this.advice, this.fromDay, this.toDay);
}

enum StageState { upcoming, now, past }

/// A stage placed on real dates for one planting.
class ScheduledStage {
  final CropStage stage;
  final DateTime from;
  final DateTime to;
  final StageState state;

  const ScheduledStage(this.stage, this.from, this.to, this.state);

  /// Whole days until this stage starts (negative once it has started).
  int daysUntilStart(DateTime now) => _day(from).difference(_day(now)).inDays;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
}

class CropSchedule {
  static const confirmNote = 'Timings are typical. Confirm with your extension officer.';

  /// Normalises "Soybeans", "soya", "Tomato" to one key.
  static String key(String crop) {
    final n = crop.trim().toLowerCase();
    if (n.startsWith('soy')) return 'soya beans';
    if (n == 'tomato') return 'tomatoes';
    if (n.startsWith('tobacco')) return 'tobacco';
    return n;
  }

  static const _stages = <String, List<CropStage>>{
    'tobacco': [
      CropStage('tob-weed', 'First weeding and top dressing', 'Weed and apply top dressing as the plants establish.', 21, 35),
      CropStage('tob-top', 'Topping and suckering', 'Top plants when about half show flower buttons, then keep suckers under control.', 56, 77),
      CropStage('tob-reap', 'Reaping (priming)', 'Reap ripe leaves in stages from the bottom of the plant. Cure each batch before the next.', 77, 126),
      CropStage('tob-grade', 'Grading and baling', 'Grade cured leaf by quality, tie into bundles and prepare bales for the floor or your contractor.', 126, 161),
    ],
    'tomatoes': [
      CropStage('tom-stake', 'Staking and first weeding', 'Put up stakes or trellis and weed around the plants.', 7, 21),
      CropStage('tom-flower', 'Flowering and fruit set', 'Water evenly. Scout weekly for blight and bollworm.', 28, 49),
      CropStage('tom-harvest', 'Harvesting', 'Pick as fruit colours. Handle gently, grade by size and keep cool until sale.', 63, 126),
    ],
    'maize': [
      CropStage('mz-weed1', 'First weeding', 'Weed at 2 to 3 weeks and keep the field clean.', 14, 21),
      CropStage('mz-top', 'Top dressing', 'Apply top dressing 4 to 6 weeks after emergence. Split the amount if rain is heavy.', 28, 42),
      CropStage('mz-weed2', 'Second weeding', 'A second weeding at 5 to 6 weeks.', 35, 42),
      CropStage('mz-harvest', 'Harvest', 'Harvest when grain moisture is below 12.5%. Dry and shell promptly.', 120, 150),
    ],
    'soya beans': [
      CropStage('soy-weed', 'Weeding', 'Keep the field weed-free while the crop establishes.', 14, 35),
      CropStage('soy-pod', 'Flowering and pod fill', 'Scout for pests and keep weeds down.', 42, 90),
      CropStage('soy-harvest', 'Harvest', 'Harvest when 90% of pods are dry. Cut and windrow before combining.', 110, 140),
    ],
  };

  /// Crops that have a schedule.
  static Iterable<String> get crops => _stages.keys;

  static bool hasSchedule(String crop) => _stages.containsKey(key(crop));

  static List<CropStage> stagesFor(String crop) => _stages[key(crop)] ?? const [];

  /// The stages of [crop] placed on dates from [plantedDate], with each one's
  /// state on [now]. Empty when the crop has no schedule.
  static List<ScheduledStage> forPlanting({
    required String crop,
    required DateTime plantedDate,
    required DateTime now,
  }) {
    final start = DateTime(plantedDate.year, plantedDate.month, plantedDate.day);
    final today = DateTime(now.year, now.month, now.day);
    return [
      for (final s in stagesFor(crop))
        () {
          final from = start.add(Duration(days: s.fromDay));
          final to = start.add(Duration(days: s.toDay));
          final state = today.isBefore(from)
              ? StageState.upcoming
              : today.isAfter(to)
                  ? StageState.past
                  : StageState.now;
          return ScheduledStage(s, from, to, state);
        }(),
    ];
  }

  /// The stage to show first: one in progress, otherwise the next to start.
  /// Null when every stage is over or the crop has no schedule.
  static ScheduledStage? current({
    required String crop,
    required DateTime plantedDate,
    required DateTime now,
  }) {
    final all = forPlanting(crop: crop, plantedDate: plantedDate, now: now);
    for (final s in all) {
      if (s.state == StageState.now) return s;
    }
    for (final s in all) {
      if (s.state == StageState.upcoming) return s;
    }
    return null;
  }
}
