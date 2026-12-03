import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/geo/device_location.dart';
import '../../../../core/geo/zimbabwe_provinces.dart';
import '../../../../core/providers/data_providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../farm/domain/farmer_readiness.dart';
import '../../domain/entities/farm.dart';
import '../providers/farm_record_providers.dart';

const _regions = ['I', 'II', 'III', 'IV', 'V'];
const _waterSources = ['rainfed', 'borehole', 'dam', 'river', 'irrigation_scheme'];
const _statuses = ['planted', 'growing', 'harvested', 'fallow'];

String _defaultSeason() {
  final now = DateTime.now();
  // The Zimbabwean season runs from about October to the following September.
  final start = now.month >= 9 ? now.year : now.year - 1;
  return '$start/${((start + 1) % 100).toString().padLeft(2, '0')}';
}

double? _parsePositive(String s) {
  final v = double.tryParse(s.trim().replaceAll(',', '.'));
  return v != null && v > 0 ? v : null;
}

/// Asks for a farm's basic details and saves it locally; it syncs when online.
Future<void> showAddFarmDialog(BuildContext context, WidgetRef ref) async {
  final formKey = GlobalKey<FormState>();
  final name = TextEditingController();
  final hectares = TextEditingController();
  final address = TextEditingController();
  final soil = TextEditingController();
  var region = 'II';
  var water = 'rainfed';
  var tenure = LandTenure.unknown;
  double? latitude;
  double? longitude;
  var locating = false;
  String? locationNote;

  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Add farm'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Farm name'),
                  textCapitalization: TextCapitalization.words,
                  validator: (v) => (v ?? '').trim().isEmpty ? 'Enter a name' : null,
                ),
                TextFormField(
                  controller: hectares,
                  decoration: const InputDecoration(labelText: 'Total size (hectares)'),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  validator: (v) => _parsePositive(v ?? '') == null ? 'Enter a size above 0' : null,
                ),
                DropdownButtonFormField<String>(
                  initialValue: region,
                  decoration: const InputDecoration(labelText: 'Agro-ecological region'),
                  items: [for (final r in _regions) DropdownMenuItem(value: r, child: Text('Region $r'))],
                  onChanged: (v) => setState(() => region = v ?? region),
                ),
                DropdownButtonFormField<String>(
                  initialValue: water,
                  decoration: const InputDecoration(labelText: 'Water source'),
                  items: [
                    for (final w in _waterSources)
                      DropdownMenuItem(value: w, child: Text(w.replaceAll('_', ' '))),
                  ],
                  onChanged: (v) => setState(() => water = v ?? water),
                ),
                DropdownButtonFormField<LandTenure>(
                  initialValue: tenure,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'How you hold the land'),
                  items: [
                    for (final t in LandTenure.values)
                      DropdownMenuItem(value: t, child: Text(t.label, overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (v) => setState(() => tenure = v ?? tenure),
                ),
                TextFormField(
                  controller: soil,
                  decoration: const InputDecoration(labelText: 'Soil type (optional)'),
                ),
                TextFormField(
                  controller: address,
                  decoration: const InputDecoration(labelText: 'Village, ward or district'),
                ),
                const SizedBox(height: 12),
                // Stand at the farm for the most accurate position.
                OutlinedButton.icon(
                  onPressed: locating
                      ? null
                      : () async {
                          setState(() {
                            locating = true;
                            locationNote = null;
                          });
                          final r = await readDeviceLocation();
                          setState(() {
                            locating = false;
                            if (r.isFound) {
                              latitude = r.latitude;
                              longitude = r.longitude;
                              final province = ZimbabweProvinces.nearest(r.latitude!, r.longitude!);
                              locationNote = province == null
                                  ? 'Saved, but this position is outside Zimbabwe. Check you are at the farm.'
                                  : 'Saved. Weather will use $province.';
                            } else {
                              locationNote = r.problem;
                            }
                          });
                        },
                  icon: locating
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.my_location_rounded),
                  label: Text(latitude == null ? 'Use my location (stand at the farm)' : 'Update my location'),
                ),
                if (latitude != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('${latitude!.toStringAsFixed(5)}, ${longitude!.toStringAsFixed(5)}'),
                  ),
                if (locationNote != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(locationNote!, style: const TextStyle(fontSize: 12)),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) Navigator.pop(ctx, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );

  if (saved != true) return;
  final farm = Farm(
    id: const Uuid().v4(),
    name: name.text.trim(),
    farmerId: ref.read(activeFarmerIdProvider),
    totalHectares: _parsePositive(hectares.text)!,
    region: region,
    soilType: soil.text.trim(),
    waterSource: water,
    landTenure: tenure,
    address: address.text.trim(),
    latitude: latitude,
    longitude: longitude,
  );
  try {
    await ref.read(farmRepositoryImplProvider).saveFarm(farm);
    ref.invalidate(farmListProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${farm.name} saved on this phone. It will sync when you are online.')),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save the farm: $e')));
    }
  }
}

/// Adds a field (plot) to [farm].
Future<void> showAddFieldDialog(BuildContext context, WidgetRef ref, Farm farm) async {
  final formKey = GlobalKey<FormState>();
  final name = TextEditingController();
  final hectares = TextEditingController();
  final crop = TextEditingController();
  final season = TextEditingController(text: _defaultSeason());
  var status = 'planted';
  DateTime? planted;

  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text('Add field to ${farm.name}'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Field name'),
                  validator: (v) => (v ?? '').trim().isEmpty ? 'Enter a name' : null,
                ),
                TextFormField(
                  controller: hectares,
                  decoration: const InputDecoration(labelText: 'Size (hectares)'),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  validator: (v) => _parsePositive(v ?? '') == null ? 'Enter a size above 0' : null,
                ),
                TextFormField(
                  controller: crop,
                  decoration: const InputDecoration(labelText: 'Crop (e.g. Tobacco)'),
                ),
                TextFormField(
                  controller: season,
                  decoration: const InputDecoration(labelText: 'Season'),
                ),
                DropdownButtonFormField<String>(
                  initialValue: status,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: [for (final s in _statuses) DropdownMenuItem(value: s, child: Text(s))],
                  onChanged: (v) => setState(() => status = v ?? status),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final now = DateTime.now();
                    final d = await showDatePicker(
                      context: ctx,
                      initialDate: planted ?? now,
                      firstDate: DateTime(now.year - 2),
                      lastDate: now.add(const Duration(days: 60)),
                      helpText: 'When was it planted?',
                    );
                    if (d != null) setState(() => planted = d);
                  },
                  icon: const Icon(Icons.event_rounded, size: 18),
                  label: Text(planted == null
                      ? 'Planting date (optional)'
                      : 'Planted ${planted!.day}/${planted!.month}/${planted!.year}'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) Navigator.pop(ctx, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );

  if (saved != true) return;
  final field = FarmField(
    id: const Uuid().v4(),
    name: name.text.trim(),
    hectares: _parsePositive(hectares.text)!,
    currentCrop: crop.text.trim().isEmpty ? 'None' : crop.text.trim(),
    season: season.text.trim(),
    status: crop.text.trim().isEmpty ? 'fallow' : status,
    plantedDate: crop.text.trim().isEmpty ? null : planted,
  );
  try {
    await ref.read(farmRepositoryImplProvider).saveField(farm.id, field);
    ref.invalidate(farmListProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${field.name} saved on this phone. It will sync when you are online.')),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save the field: $e')));
    }
  }
}
