import 'package:geolocator/geolocator.dart';
import 'package:classtrack/features/attendance/domain/entities/geo_position.dart';
import 'package:classtrack/features/attendance/domain/entities/location_failure.dart';
import 'package:classtrack/features/attendance/domain/repositories/location_repository.dart';

/// Location through the `geolocator` plugin. Permission is "while in use" only (NFR2).
class GeolocatorLocationRepository implements LocationRepository {
  @override
  Future<GeoPosition> currentPosition() async {
    // 1) GPS switched on?
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationFailure(
        'Location is turned off. Please enable GPS.',
        LocationProblem.serviceOff,
      );
    }
    // 2) Permission granted? Ask once if not.
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const LocationFailure(
        'Location permission denied. ClassTrack needs it to check you are in class.',
        LocationProblem.denied,
      );
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationFailure(
        'Location permission is blocked. Enable it from app settings.',
        LocationProblem.deniedForever,
      );
    }
    // 3) Read a fresh, high-accuracy fix (15 s max so the UI never hangs).
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return GeoPosition(
        latitude: p.latitude,
        longitude: p.longitude,
        accuracy: p.accuracy,
        isMocked: p.isMocked,
      );
    } catch (_) {
      throw const LocationFailure('Could not get a GPS fix. Move near a window and try again.');
    }
  }

  @override
  Future<void> openSettings(LocationProblem problem) async {
    if (problem == LocationProblem.serviceOff) {
      await Geolocator.openLocationSettings();
    } else {
      await Geolocator.openAppSettings();
    }
  }
}
