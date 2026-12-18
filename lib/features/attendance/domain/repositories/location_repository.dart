import 'package:classtrack/features/attendance/domain/entities/geo_position.dart';
import 'package:classtrack/features/attendance/domain/entities/location_failure.dart';

/// Contract for reading the device location.
/// Implemented by `GeolocatorLocationRepository` (data) and by fakes in tests.
abstract interface class LocationRepository {
  /// Checks GPS + permission, then returns the current position.
  /// Throws [LocationFailure] with a readable message otherwise.
  Future<GeoPosition> currentPosition();

  /// Opens the system screen that fixes [problem].
  Future<void> openSettings(LocationProblem problem);
}
