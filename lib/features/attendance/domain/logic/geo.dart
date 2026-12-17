import 'dart:math' as math;

/// Distance math, pure Dart (unit tested, no device needed).
///
/// The app uses it only to SHOW the student how far they are before they tap
/// PUNCH IN. The decision is made again by the `submitAttendance` Cloud
/// Function with the same formula, because a phone can fake its location.
class Geo {
  const Geo._();

  static const _earthRadiusMeters = 6371000.0;

  /// Haversine distance in meters between two lat/lng points.
  static double distanceMeters(double lat1, double lon1, double lat2, double lon2) {
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(lat2 - lat1);
    final dLon = rad(lon2 - lon1);
    final a = math.pow(math.sin(dLat / 2), 2) +
        math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLon / 2), 2);
    return 2 * _earthRadiusMeters * math.asin(math.sqrt(a));
  }

  /// Inside when the distance is at most the radius (the boundary counts as inside,
  /// same as `distance <= radius` on the server).
  static bool isWithinRadius(double distance, num radius) {
    if (distance.isNaN || distance < 0 || radius <= 0) return false;
    return distance <= radius;
  }
}
