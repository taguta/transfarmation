import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/geo/device_location.dart';
import '../../../../core/providers/data_providers.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_theme.dart';
import '../../domain/crop_schedule.dart';
import '../../domain/entities/farm.dart';
import '../../domain/field_boundary.dart';
import '../providers/farm_record_providers.dart';

final _date = DateFormat.yMMMd();

/// A field's planting date, crop calendar and boundary, in one place.
Future<void> showFieldDetailSheet(BuildContext context, WidgetRef ref, Farm farm, FarmField field) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (ctx, controller) => _FieldDetail(farm: farm, initial: field, ref: ref, scroll: controller),
    ),
  );
}

class _FieldDetail extends StatefulWidget {
  final Farm farm;
  final FarmField initial;
  final WidgetRef ref;
  final ScrollController scroll;
  const _FieldDetail({required this.farm, required this.initial, required this.ref, required this.scroll});

  @override
  State<_FieldDetail> createState() => _FieldDetailState();
}

class _FieldDetailState extends State<_FieldDetail> {
  late FarmField _field = widget.initial;
  bool _recording = false;
  FieldBoundary _draft = const FieldBoundary([]);
  bool _locating = false;
  String? _note;

  Future<void> _save(FarmField updated) async {
    setState(() => _field = updated);
    try {
      await widget.ref.read(farmRepositoryImplProvider).saveField(widget.farm.id, updated);
      widget.ref.invalidate(farmListProvider);
    } catch (e) {
      if (mounted) setState(() => _note = 'Could not save: $e');
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _field.plantedDate ?? now,
      firstDate: DateTime(now.year - 2),
      lastDate: now.add(const Duration(days: 60)),
      helpText: 'When was it planted?',
    );
    if (picked != null) await _save(_field.copyWith(plantedDate: picked));
  }

  Future<void> _addCorner() async {
    setState(() {
      _locating = true;
      _note = null;
    });
    final r = await readDeviceLocation();
    if (!mounted) return;
    setState(() {
      _locating = false;
      if (!r.isFound) {
        _note = r.problem;
        return;
      }
      final next = _draft.withPoint(GeoPoint(r.latitude!, r.longitude!));
      _note = identical(next, _draft) ? 'That is the same corner as the last one. Walk to the next corner.' : null;
      _draft = next;
    });
  }

  Future<void> _saveBoundary() async {
    if (!_draft.isValid) return;
    setState(() => _recording = false);
    await _save(_field.copyWith(boundary: _draft));
  }

  @override
  Widget build(BuildContext context) {
    final f = _field;
    final now = DateTime.now();
    return ListView(
      controller: widget.scroll,
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.xxl),
      children: [
        Text(f.name, style: AppTextStyles.h2),
        Text(
          '${f.currentCrop}  |  ${f.hectares} ha  |  ${f.status}',
          style: AppTextStyles.bodyMd.copyWith(color: Palette.textSecondary),
        ),
        if (_note != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(_note!, style: AppTextStyles.bodySm.copyWith(color: AppColors.error)),
        ],

        // ── Planting date and calendar ─────────────────────────────
        const SizedBox(height: AppSpacing.xl),
        Text('Planting date and calendar', style: AppTextStyles.h3),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: Text(
                f.plantedDate == null ? 'Not set' : 'Planted ${_date.format(f.plantedDate!)}',
                style: AppTextStyles.bodyMd,
              ),
            ),
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.event_rounded, size: 18),
              label: Text(f.plantedDate == null ? 'Set date' : 'Change'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (f.plantedDate == null)
          Text(
            'Set the planting date (the transplanting date for tobacco and tomatoes) to see what to do and when.',
            style: AppTextStyles.bodySm.copyWith(color: Palette.textSecondary),
          )
        else if (!CropSchedule.hasSchedule(f.currentCrop))
          Text(
            'There is no calendar for "${f.currentCrop}" yet. Calendars exist for ${CropSchedule.crops.join(', ')}.',
            style: AppTextStyles.bodySm.copyWith(color: Palette.textSecondary),
          )
        else ...[
          for (final st in CropSchedule.forPlanting(crop: f.currentCrop, plantedDate: f.plantedDate!, now: now))
            _StageTile(stage: st, now: now),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Draft timings. ${CropSchedule.confirmNote}',
            style: AppTextStyles.caption.copyWith(color: Palette.textTertiary),
          ),
        ],

        // ── Boundary ───────────────────────────────────────────────
        const SizedBox(height: AppSpacing.xl),
        Text('Field boundary', style: AppTextStyles.h3),
        const SizedBox(height: AppSpacing.sm),
        if (_recording) ..._recorder() else ..._boundaryView(f),
      ],
    );
  }

  List<Widget> _boundaryView(FarmField f) {
    final b = f.boundary;
    if (b.points.isEmpty) {
      return [
        Text(
          'Not recorded. Walk round the edge of the field and record each corner. '
          'The app then works out the real size.',
          style: AppTextStyles.bodySm.copyWith(color: Palette.textSecondary),
        ),
        const SizedBox(height: AppSpacing.sm),
        FilledButton.icon(
          onPressed: () => setState(() {
            _recording = true;
            _draft = const FieldBoundary([]);
            _note = null;
          }),
          icon: const Icon(Icons.hiking_rounded),
          label: const Text('Record boundary'),
        ),
      ];
    }
    final walked = b.areaHectares;
    return [
      SizedBox(height: 180, child: _BoundaryPreview(points: b.points)),
      const SizedBox(height: AppSpacing.sm),
      Text(
        '${b.points.length} corners  |  ${walked.toStringAsFixed(2)} ha walked',
        style: AppTextStyles.labelLg,
      ),
      if (b.differsFromDeclared(f.hectares))
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            'You entered ${f.hectares} ha but the walked outline is ${walked.toStringAsFixed(2)} ha. '
            'A corner may be missing, or the size may need correcting.',
            style: AppTextStyles.bodySm.copyWith(color: AppColors.warning),
          ),
        ),
      const SizedBox(height: AppSpacing.sm),
      OutlinedButton.icon(
        onPressed: () => setState(() {
          _recording = true;
          _draft = const FieldBoundary([]);
          _note = null;
        }),
        icon: const Icon(Icons.refresh_rounded, size: 18),
        label: const Text('Record again'),
      ),
    ];
  }

  List<Widget> _recorder() {
    final problem = _draft.hasEnoughPoints ? _draft.problem : null;
    return [
      Text(
        'Stand at one corner and tap "Add corner here". Walk to the next corner and repeat, going '
        'round the field in order. Use at least ${FieldBoundary.minPoints} corners.',
        style: AppTextStyles.bodySm.copyWith(color: Palette.textSecondary),
      ),
      const SizedBox(height: AppSpacing.sm),
      if (_draft.points.isNotEmpty) SizedBox(height: 180, child: _BoundaryPreview(points: _draft.points)),
      const SizedBox(height: AppSpacing.sm),
      Text(
        _draft.hasEnoughPoints
            ? '${_draft.points.length} corners  |  ${_draft.areaHectares.toStringAsFixed(2)} ha so far'
            : '${_draft.points.length} corner${_draft.points.length == 1 ? '' : 's'} recorded',
        style: AppTextStyles.labelLg,
      ),
      if (problem != null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(problem, style: AppTextStyles.bodySm.copyWith(color: AppColors.error)),
        ),
      const SizedBox(height: AppSpacing.sm),
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          FilledButton.icon(
            onPressed: _locating ? null : _addCorner,
            icon: _locating
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.add_location_alt_rounded),
            label: const Text('Add corner here'),
          ),
          OutlinedButton(
            onPressed: _draft.points.isEmpty ? null : () => setState(() => _draft = _draft.withoutLast()),
            child: const Text('Undo last'),
          ),
          FilledButton.tonal(
            onPressed: _draft.isValid ? _saveBoundary : null,
            child: const Text('Save boundary'),
          ),
          TextButton(onPressed: () => setState(() => _recording = false), child: const Text('Cancel')),
        ],
      ),
    ];
  }
}

class _StageTile extends StatelessWidget {
  final ScheduledStage stage;
  final DateTime now;
  const _StageTile({required this.stage, required this.now});

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (stage.state) {
      StageState.now => ('Now', AppColors.success),
      StageState.upcoming => (
          'In ${stage.daysUntilStart(now)} days',
          AppColors.primary,
        ),
      StageState.past => ('Done', Palette.textTertiary),
    };
    return Container(
      margin: const EdgeInsets.only(top: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: stage.state == StageState.now ? AppColors.success : Palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(stage.stage.label, style: AppTextStyles.labelLg)),
              Text(label, style: AppTextStyles.labelSm.copyWith(color: color, fontWeight: FontWeight.w700)),
            ],
          ),
          Text(
            '${_date.format(stage.from)} to ${_date.format(stage.to)}',
            style: AppTextStyles.caption.copyWith(color: Palette.textSecondary),
          ),
          const SizedBox(height: 2),
          Text(stage.stage.advice, style: AppTextStyles.bodySm),
        ],
      ),
    );
  }
}

/// Draws the recorded corners. Only real points are drawn, scaled to fit.
class _BoundaryPreview extends StatelessWidget {
  final List<GeoPoint> points;
  const _BoundaryPreview({required this.points});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Palette.primarySurface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: Palette.border),
      ),
      child: CustomPaint(painter: _BoundaryPainter(points), size: Size.infinite),
    );
  }
}

class _BoundaryPainter extends CustomPainter {
  final List<GeoPoint> points;
  _BoundaryPainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final lats = points.map((p) => p.lat), lons = points.map((p) => p.lon);
    final minLat = lats.reduce((a, b) => a < b ? a : b), maxLat = lats.reduce((a, b) => a > b ? a : b);
    final minLon = lons.reduce((a, b) => a < b ? a : b), maxLon = lons.reduce((a, b) => a > b ? a : b);
    const pad = 16.0;
    final spanLat = (maxLat - minLat).abs() < 1e-9 ? 1e-6 : maxLat - minLat;
    final spanLon = (maxLon - minLon).abs() < 1e-9 ? 1e-6 : maxLon - minLon;
    // Keep the true shape: one scale for both directions.
    final kx = 111320 * 0.95; // metres per degree of longitude near Zimbabwe (approx.)
    const ky = 110540.0;
    final wM = spanLon * kx, hM = spanLat * ky;
    final scale = math.min((size.width - 2 * pad) / (wM == 0 ? 1 : wM), (size.height - 2 * pad) / (hM == 0 ? 1 : hM));
    Offset at(GeoPoint p) => Offset(
          pad + (p.lon - minLon) * kx * scale,
          size.height - pad - (p.lat - minLat) * ky * scale,
        );
    final path = Path()..moveTo(at(points.first).dx, at(points.first).dy);
    for (final p in points.skip(1)) {
      path.lineTo(at(p).dx, at(p).dy);
    }
    if (points.length >= 3) path.close();
    canvas.drawPath(path, Paint()..color = AppColors.primary.withValues(alpha: 0.18));
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    for (var i = 0; i < points.length; i++) {
      final o = at(points[i]);
      canvas.drawCircle(o, 4, Paint()..color = AppColors.primary);
      final tp = TextPainter(
        text: TextSpan(text: '${i + 1}', style: const TextStyle(fontSize: 11, color: Colors.black87)),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      tp.paint(canvas, o + const Offset(6, -14));
    }
  }

  @override
  bool shouldRepaint(covariant _BoundaryPainter old) => old.points != points;
}
