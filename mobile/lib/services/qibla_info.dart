import 'dart:math' as math;

import 'package:geomag/geomag.dart';

import 'wmm2025.dart';

/// Kaaba coordinates.
const kaabaLat = 21.422487;
const kaabaLng = 39.826206;

final _geoMag = GeoMag.fromWmmCof(WmmCof.fromString(wmm2025Cof));

/// Magnetic declination in degrees (positive = east) for the given place and date,
/// using the World Magnetic Model 2025.
double magneticDeclination(double lat, double lng, {DateTime? at}) {
  final d = at ?? DateTime.now();
  return _geoMag.calculate(lat, lng, 0, d).dec;
}

/// Great-circle distance to the Kaaba in kilometres (haversine).
double distanceToKaabaKm(double lat, double lng) {
  const r = 6371.0088;
  double rad(double x) => x * math.pi / 180;
  final dLat = rad(kaabaLat - lat), dLng = rad(kaabaLng - lng);
  final a =
      math.pow(math.sin(dLat / 2), 2) + math.cos(rad(lat)) * math.cos(rad(kaabaLat)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * r * math.asin(math.sqrt(a));
}
