import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

import 'settings.dart';

enum LocateError { serviceDisabled, denied, deniedForever, failed }

class LocationResult {
  final SavedLocation? location;
  final LocateError? error;
  const LocationResult(this.location, this.error);
}

/// Automatic location (page 002): GPS position + reverse geocoding for the
/// city name and country flag. There is no manual city selection by design.
class LocationService {
  /// Re-detect automatically when the saved location is older than this.
  static const maxAge = Duration(hours: 6);

  static Future<LocationResult> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return const LocationResult(null, LocateError.serviceDisabled);
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.deniedForever) return const LocationResult(null, LocateError.deniedForever);
      if (perm == LocationPermission.denied) return const LocationResult(null, LocateError.denied);

      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 20)),
        );
      } catch (e) {
        debugPrint('gps: $e');
        // Last known position as fallback (e.g. indoors, GPS timeout).
        if (!kIsWeb) pos = await Geolocator.getLastKnownPosition();
      }
      if (pos == null) return const LocationResult(null, LocateError.failed);
      return LocationResult(await _describe(pos.latitude, pos.longitude), null);
    } catch (e) {
      debugPrint('location: $e');
      return const LocationResult(null, LocateError.failed);
    }
  }

  static Future<SavedLocation> _describe(double lat, double lng) async {
    String? city, country, code;
    try {
      final marks = await Geocoding().placemarkFromCoordinates(lat, lng);
      if (marks.isNotEmpty) {
        final m = marks.first;
        city = [
          m.locality,
          m.subAdministrativeArea,
          m.administrativeArea,
        ].firstWhere((s) => s != null && s.isNotEmpty, orElse: () => null);
        country = m.country;
        code = m.isoCountryCode;
      }
    } catch (e) {
      debugPrint('geocoding: $e');
    }
    return SavedLocation(
      lat,
      lng,
      city ?? '${lat.toStringAsFixed(3)}, ${lng.toStringAsFixed(3)}',
      country: country,
      countryCode: code,
      updatedAt: DateTime.now(),
    );
  }

  static Future<void> openSettings(LocateError error) async {
    if (error == LocateError.serviceDisabled) {
      await Geolocator.openLocationSettings();
    } else {
      await Geolocator.openAppSettings();
    }
  }
}
