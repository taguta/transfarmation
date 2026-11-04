import 'dart:math' as math;

/// The province a farm's GPS position is in, worked out from the nearest of
/// several well-known towns in each province.
///
/// This is an approximation, not a boundary check: a farm close to a provincial
/// border can be assigned to the neighbour. The weather screen says which
/// province it is using so a farmer can notice a mistake.
///
/// Weather data is kept per province. The `centres` below must match
/// `REGIONS` in `functions/src/weather.ts`, which a test checks.
class ZimbabweProvinces {
  /// Where the weather is fetched for each province (matches the Cloud Function).
  static const centres = <String, ({double lat, double lon})>{
    'Harare': (lat: -17.83, lon: 31.05),
    'Bulawayo': (lat: -20.15, lon: 28.58),
    'Manicaland': (lat: -18.97, lon: 32.67),
    'Mashonaland Central': (lat: -17.3, lon: 31.33),
    'Mashonaland East': (lat: -18.19, lon: 31.55),
    'Mashonaland West': (lat: -17.37, lon: 30.2),
    'Masvingo': (lat: -20.07, lon: 30.83),
    'Matabeleland North': (lat: -18.93, lon: 27.8),
    'Matabeleland South': (lat: -20.93, lon: 29.0),
    'Midlands': (lat: -19.45, lon: 29.82),
  };

  /// Towns used to decide which province a position is in. Several per
  /// province, because a province is far larger than the distance from one
  /// centre (Mutoko, for example, is nearer Bindura than Marondera).
  static const anchors = <String, List<({double lat, double lon})>>{
    'Harare': [(lat: -17.83, lon: 31.05)],
    'Bulawayo': [(lat: -20.15, lon: 28.58)],
    'Manicaland': [
      (lat: -18.97, lon: 32.67), // Mutare
      (lat: -20.19, lon: 32.62), // Chipinge
      (lat: -18.53, lon: 32.13), // Rusape
      (lat: -18.22, lon: 32.75), // Nyanga
      (lat: -19.8, lon: 32.87), // Chimanimani
    ],
    'Mashonaland Central': [
      (lat: -17.3, lon: 31.33), // Bindura
      (lat: -17.03, lon: 30.85), // Mvurwi
      (lat: -17.31, lon: 31.57), // Shamva
      (lat: -16.77, lon: 31.58), // Mount Darwin
      (lat: -16.66, lon: 30.7), // Guruve
    ],
    'Mashonaland East': [
      (lat: -18.19, lon: 31.55), // Marondera
      (lat: -17.4, lon: 32.22), // Mutoko
      (lat: -17.65, lon: 31.78), // Murehwa
      (lat: -18.13, lon: 31.85), // Macheke
      (lat: -18.63, lon: 31.57), // Wedza
      (lat: -19.02, lon: 30.88), // Chivhu
    ],
    'Mashonaland West': [
      (lat: -17.37, lon: 30.2), // Chinhoyi
      (lat: -16.82, lon: 29.7), // Karoi
      (lat: -18.33, lon: 29.91), // Kadoma
      (lat: -18.13, lon: 30.15), // Chegutu
      (lat: -17.88, lon: 30.7), // Norton
      (lat: -16.52, lon: 28.8), // Kariba
    ],
    'Masvingo': [
      (lat: -20.07, lon: 30.83), // Masvingo
      (lat: -21.05, lon: 31.67), // Chiredzi
    ],
    'Matabeleland North': [
      (lat: -18.37, lon: 26.5), // Hwange
      (lat: -17.93, lon: 25.83), // Victoria Falls
      (lat: -18.93, lon: 27.8), // Lupane
      (lat: -17.62, lon: 27.33), // Binga
    ],
    'Matabeleland South': [
      (lat: -20.93, lon: 29.0), // Gwanda
      (lat: -22.22, lon: 30.0), // Beitbridge
      (lat: -20.48, lon: 27.82), // Plumtree
    ],
    'Midlands': [
      (lat: -19.45, lon: 29.82), // Gweru
      (lat: -18.93, lon: 29.81), // Kwekwe
      (lat: -19.67, lon: 30.0), // Shurugwi
      (lat: -20.33, lon: 30.06), // Zvishavane
      (lat: -18.2, lon: 28.93), // Gokwe
    ],
  };

  /// Rough bounds of Zimbabwe, with a small margin.
  static bool isInZimbabwe(double lat, double lon) =>
      lat >= -22.6 && lat <= -15.5 && lon >= 25.1 && lon <= 33.2;

  /// The province of the nearest anchor town, or null when the position is not
  /// in Zimbabwe (so a mistyped or wrong-country position never picks one).
  static String? nearest(double lat, double lon) {
    if (!isInZimbabwe(lat, lon)) return null;
    String? best;
    var bestKm = double.infinity;
    anchors.forEach((province, towns) {
      for (final t in towns) {
        final km = _distanceKm(lat, lon, t.lat, t.lon);
        if (km < bestKm) {
          bestKm = km;
          best = province;
        }
      }
    });
    return best;
  }

  static double _distanceKm(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0;
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(lat2 - lat1);
    final dLon = rad(lon2 - lon1);
    final a = math.pow(math.sin(dLat / 2), 2) +
        math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLon / 2), 2);
    return 2 * r * math.asin(math.sqrt(a));
  }
}
