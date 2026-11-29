import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

import 'settings.dart';

/// Cities offered when GPS is unavailable or permission is denied.
const presetCities = <SavedLocation>[
  SavedLocation(40.4093, 49.8671, 'Bakı'),
  SavedLocation(40.6828, 46.3606, 'Gəncə'),
  SavedLocation(40.5855, 49.6317, 'Sumqayıt'),
  SavedLocation(40.8389, 47.6744, 'Şəki'),
  SavedLocation(38.7543, 48.8506, 'Lənkəran'),
  SavedLocation(40.9981, 47.8700, 'Qəbələ'),
  SavedLocation(39.2089, 45.4122, 'Naxçıvan'),
  SavedLocation(40.6140, 47.1503, 'Yevlax'),
  SavedLocation(41.4300, 48.4300, 'Quba'),
  SavedLocation(39.9356, 48.9203, 'Şirvan'),
  SavedLocation(55.7558, 37.6173, 'Москва'),
  SavedLocation(59.9343, 30.3351, 'Санкт-Петербург'),
  SavedLocation(55.7963, 49.1088, 'Казань'),
  SavedLocation(42.9849, 47.5047, 'Махачкала'),
  SavedLocation(43.3180, 45.6982, 'Грозный'),
  SavedLocation(54.7388, 55.9721, 'Уфа'),
  SavedLocation(41.0082, 28.9784, 'İstanbul'),
  SavedLocation(39.9334, 32.8597, 'Ankara'),
  SavedLocation(41.7151, 44.8271, 'Tbilisi'),
  SavedLocation(43.2389, 76.8897, 'Алматы'),
  SavedLocation(41.2995, 69.2401, 'Ташкент'),
];

enum LocateError { serviceDisabled, denied }

class LocationResult {
  final SavedLocation? location;
  final LocateError? error;
  const LocationResult(this.location, this.error);
}

class LocationService {
  static Future<LocationResult> current() async {
    if (!await Geolocator.isLocationServiceEnabled()) return const LocationResult(null, LocateError.serviceDisabled);
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      return const LocationResult(null, LocateError.denied);
    }
    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 20)),
    );
    var name = '${pos.latitude.toStringAsFixed(3)}, ${pos.longitude.toStringAsFixed(3)}';
    try {
      final marks = await Geocoding().placemarkFromCoordinates(pos.latitude, pos.longitude);
      if (marks.isNotEmpty) {
        final m = marks.first;
        final city = [
          m.locality,
          m.subAdministrativeArea,
          m.administrativeArea,
        ].firstWhere((s) => s != null && s.isNotEmpty, orElse: () => null);
        if (city != null) name = city;
      }
    } catch (e) {
      debugPrint('geocoding: $e');
    }
    return LocationResult(SavedLocation(pos.latitude, pos.longitude, name), null);
  }
}
