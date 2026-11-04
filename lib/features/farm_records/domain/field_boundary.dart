import 'dart:convert';
import 'dart:math' as math;

import '../../../core/geo/zimbabwe_provinces.dart';

/// A point on the ground, from the phone's GPS.
class GeoPoint {
  final double lat;
  final double lon;
  const GeoPoint(this.lat, this.lon);

  Map<String, double> toJson() => {'lat': lat, 'lon': lon};

  factory GeoPoint.fromJson(Map<dynamic, dynamic> j) =>
      GeoPoint((j['lat'] as num).toDouble(), (j['lon'] as num).toDouble());

  @override
  bool operator ==(Object other) => other is GeoPoint && other.lat == lat && other.lon == lon;

  @override
  int get hashCode => Object.hash(lat, lon);
}

/// The outline of a field, walked and recorded point by point with GPS.
///
/// Everything here comes from points the farmer actually recorded. Nothing is
/// drawn or guessed.
class FieldBoundary {
  final List<GeoPoint> points;
  const FieldBoundary(this.points);

  static const minPoints = 3;

  /// A boundary smaller than this is almost certainly a mistake (about 10 m by 10 m).
  static const minHectares = 0.01;

  /// Two corners closer than this are the same corner (GPS wobble while standing still).
  static const duplicateMetres = 2.0;

  static const _metresPerDegLat = 110540.0;
  static const _metresPerDegLon = 111320.0;

  bool get hasEnoughPoints => points.length >= minPoints;

  /// Area in hectares, on a flat projection around the field. Accurate to well
  /// under 1% for any field a farmer can walk round.
  double get areaHectares {
    if (!hasEnoughPoints) return 0;
    final lat0 = points.map((p) => p.lat).reduce((a, b) => a + b) / points.length;
    final lon0 = points.map((p) => p.lon).reduce((a, b) => a + b) / points.length;
    final kx = _metresPerDegLon * math.cos(lat0 * math.pi / 180);
    final xs = [for (final p in points) (p.lon - lon0) * kx];
    final ys = [for (final p in points) (p.lat - lat0) * _metresPerDegLat];
    var twice = 0.0;
    for (var i = 0; i < points.length; i++) {
      final j = (i + 1) % points.length;
      twice += xs[i] * ys[j] - xs[j] * ys[i];
    }
    return twice.abs() / 2 / 10000;
  }

  /// Why this outline cannot be saved, or null when it is fine.
  String? get problem {
    if (!hasEnoughPoints) return 'Record at least $minPoints corners.';
    for (final p in points) {
      if (!ZimbabweProvinces.isInZimbabwe(p.lat, p.lon)) {
        return 'A corner is outside Zimbabwe. Stand at the field and record it again.';
      }
    }
    // Crossing first: a bow-tie from corners recorded out of order has almost no net area.
    if (_crosses()) return 'The edges cross each other. Record the corners in order, going round the field.';
    if (areaHectares < minHectares) return 'The outline is too small. Walk the whole edge of the field.';
    return null;
  }

  bool get isValid => problem == null;

  /// True when the walked area is far from the size the farmer entered, which
  /// usually means a missed corner or a wrong size.
  bool differsFromDeclared(double declaredHectares, {double tolerance = 0.25}) {
    if (declaredHectares <= 0 || !hasEnoughPoints) return false;
    return (areaHectares - declaredHectares).abs() / declaredHectares > tolerance;
  }

  /// Distance in metres between two points.
  static double metresBetween(GeoPoint a, GeoPoint b) {
    final dy = (b.lat - a.lat) * _metresPerDegLat;
    final dx = (b.lon - a.lon) * _metresPerDegLon * math.cos((a.lat + b.lat) / 2 * math.pi / 180);
    return math.sqrt(dx * dx + dy * dy);
  }

  /// Adds [p] unless it is the same corner as the last one.
  FieldBoundary withPoint(GeoPoint p) {
    if (points.isNotEmpty && metresBetween(points.last, p) < duplicateMetres) return this;
    return FieldBoundary([...points, p]);
  }

  FieldBoundary withoutLast() =>
      FieldBoundary(points.isEmpty ? const [] : points.sublist(0, points.length - 1));

  bool _crosses() {
    final n = points.length;
    if (n < 4) return false;
    for (var i = 0; i < n; i++) {
      final a1 = points[i], a2 = points[(i + 1) % n];
      for (var j = i + 1; j < n; j++) {
        // Edges that share a corner always touch: skip neighbours.
        if (j == i || (j + 1) % n == i || (i + 1) % n == j) continue;
        final b1 = points[j], b2 = points[(j + 1) % n];
        if (_segmentsIntersect(a1, a2, b1, b2)) return true;
      }
    }
    return false;
  }

  static double _cross(GeoPoint o, GeoPoint a, GeoPoint b) =>
      (a.lon - o.lon) * (b.lat - o.lat) - (a.lat - o.lat) * (b.lon - o.lon);

  static bool _segmentsIntersect(GeoPoint p1, GeoPoint p2, GeoPoint p3, GeoPoint p4) {
    final d1 = _cross(p3, p4, p1), d2 = _cross(p3, p4, p2);
    final d3 = _cross(p1, p2, p3), d4 = _cross(p1, p2, p4);
    return ((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) && ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0));
  }

  String toJsonText() => jsonEncode([for (final p in points) p.toJson()]);

  static FieldBoundary fromJsonText(String? text) {
    if (text == null || text.isEmpty) return const FieldBoundary([]);
    try {
      final list = jsonDecode(text) as List;
      return FieldBoundary([for (final e in list) GeoPoint.fromJson(e as Map)]);
    } catch (_) {
      return const FieldBoundary([]);
    }
  }

  static FieldBoundary fromList(List<dynamic>? list) {
    if (list == null) return const FieldBoundary([]);
    try {
      return FieldBoundary([for (final e in list) GeoPoint.fromJson(e as Map)]);
    } catch (_) {
      return const FieldBoundary([]);
    }
  }
}
