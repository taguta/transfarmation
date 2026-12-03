import '../../../farm/domain/farmer_readiness.dart';
import '../field_boundary.dart';

/// A farm profile with GPS boundary and records.
class Farm {
  final String id;
  final String name;
  final String farmerId;
  final double totalHectares;
  final String region; // agro-ecological region I-V
  final String soilType;
  final String waterSource; // rainfed, borehole, dam, river, irrigation_scheme
  final double? latitude;
  final double? longitude;
  final String address;

  /// The farmer's own statement of how they hold the land.
  final LandTenure landTenure;
  final List<FarmField> fields;
  final List<LivestockRecord> livestockRecords;

  const Farm({
    required this.id,
    required this.name,
    required this.farmerId,
    required this.totalHectares,
    required this.region,
    required this.soilType,
    required this.waterSource,
    this.latitude,
    this.longitude,
    required this.address,
    this.landTenure = LandTenure.unknown,
    this.fields = const [],
    this.livestockRecords = const [],
  });
}

/// A farm field/plot with crop rotation history.
class FarmField {
  final String id;
  final String name;
  final double hectares;
  final String currentCrop;
  final String season; // 2025/26, 2026/27
  final String status; // planted, growing, harvested, fallow
  final List<FieldExpense> expenses;
  final double? yieldTonnes;

  /// When the crop was planted (transplanted, for tobacco and tomatoes). The
  /// crop calendar for this field is counted from this date.
  final DateTime? plantedDate;

  /// The field's outline, from GPS points the farmer recorded. Empty when not recorded.
  final FieldBoundary boundary;

  const FarmField({
    required this.id,
    required this.name,
    required this.hectares,
    required this.currentCrop,
    required this.season,
    required this.status,
    this.expenses = const [],
    this.yieldTonnes,
    this.plantedDate,
    this.boundary = const FieldBoundary([]),
  });

  FarmField copyWith({DateTime? plantedDate, FieldBoundary? boundary}) => FarmField(
    id: id,
    name: name,
    hectares: hectares,
    currentCrop: currentCrop,
    season: season,
    status: status,
    expenses: expenses,
    yieldTonnes: yieldTonnes,
    plantedDate: plantedDate ?? this.plantedDate,
    boundary: boundary ?? this.boundary,
  );

  double get totalExpenses => expenses.fold(0, (s, e) => s + e.amount);
  double get costPerHectare => hectares > 0 ? totalExpenses / hectares : 0;
}

/// An expense entry for a field.
class FieldExpense {
  final String id;
  final String category; // seed, fertilizer, chemicals, labour, equipment, transport, other
  final String description;
  final double amount;
  final DateTime date;

  const FieldExpense({
    required this.id,
    required this.category,
    required this.description,
    required this.amount,
    required this.date,
  });
}

/// Individual livestock record.
class LivestockRecord {
  final String id;
  final String type; // cattle, goat, poultry, pig
  final String? tagNumber;
  final String? name;
  final String breed;
  final String sex;
  final DateTime? dateOfBirth;
  final double? weight;
  final String status; // active, sold, deceased
  final List<VetEvent> vetEvents;

  const LivestockRecord({
    required this.id,
    required this.type,
    this.tagNumber,
    this.name,
    required this.breed,
    required this.sex,
    this.dateOfBirth,
    this.weight,
    required this.status,
    this.vetEvents = const [],
  });
}

/// Veterinary event for livestock.
class VetEvent {
  final String id;
  final String type; // vaccination, treatment, deworming, dipping, examination
  final String description;
  final DateTime date;
  final String? administeredBy;

  const VetEvent({
    required this.id,
    required this.type,
    required this.description,
    required this.date,
    this.administeredBy,
  });
}
