/// A harvested field, shown as a batch.
///
/// The harvest date and the grade are not recorded anywhere in the app yet, so
/// they are null and the screen says "Not recorded". They must never be
/// invented. The weight is the yield the farmer entered for the field.
class TraceabilityBatch {
  final String id;
  final String crop;
  final DateTime? harvestDate;
  final double? weightTonnes;
  final String? quality;
  final String farmName;

  const TraceabilityBatch({
    required this.id,
    required this.crop,
    this.harvestDate,
    this.weightTonnes,
    this.quality,
    required this.farmName,
  });

  String get weightText => weightTonnes == null ? 'Not recorded' : '$weightTonnes tonnes';
}
