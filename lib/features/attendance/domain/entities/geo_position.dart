import 'package:equatable/equatable.dart';

/// A GPS fix, independent of the location plugin.
class GeoPosition extends Equatable {
  const GeoPosition({
    required this.latitude,
    required this.longitude,
    this.accuracy = 0,
    this.isMocked = false,
  });

  final double latitude;
  final double longitude;

  /// Estimated horizontal accuracy in meters.
  final double accuracy;

  /// True when Android reports the fix comes from a mock-location app.
  /// Sent to the server, which rejects the attempt (security risk: fake GPS).
  final bool isMocked;

  @override
  List<Object?> get props => [latitude, longitude, accuracy, isMocked];
}
