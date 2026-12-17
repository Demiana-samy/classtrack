import 'package:classtrack/features/attendance/domain/logic/geo.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pure Dart: no device, emulator or GPS needed.
void main() {
  group('Geo.isWithinRadius (radius check)', () {
    test('23 m with a 50 m radius is inside (assignment "accepted" example)', () {
      expect(Geo.isWithinRadius(23, 50), isTrue);
    });

    test('183 m with a 50 m radius is outside (assignment "rejected" example)', () {
      expect(Geo.isWithinRadius(183, 50), isFalse);
    });

    test('boundary: distance == radius counts as inside', () {
      expect(Geo.isWithinRadius(50, 50), isTrue);
    });

    test('just over the boundary is outside', () {
      expect(Geo.isWithinRadius(50.01, 50), isFalse);
    });

    test('invalid input is never inside', () {
      expect(Geo.isWithinRadius(-1, 50), isFalse);
      expect(Geo.isWithinRadius(double.nan, 50), isFalse);
      expect(Geo.isWithinRadius(10, 0), isFalse);
    });
  });

  group('Geo.distanceMeters (Haversine, same formula as the Cloud Function)', () {
    test('same point is 0 m', () {
      expect(Geo.distanceMeters(30.0444, 31.2357, 30.0444, 31.2357), 0);
    });

    test('0.001 degree of latitude is about 111 m', () {
      final d = Geo.distanceMeters(30.0444, 31.2357, 30.0454, 31.2357);
      expect(d, closeTo(111.2, 0.5));
    });

    test('is symmetric', () {
      final a = Geo.distanceMeters(30.0444, 31.2357, 30.0450, 31.2370);
      final b = Geo.distanceMeters(30.0450, 31.2370, 30.0444, 31.2357);
      expect(a, closeTo(b, 1e-9));
    });
  });
}
