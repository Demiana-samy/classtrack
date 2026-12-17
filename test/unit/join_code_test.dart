import 'dart:math';

import 'package:classtrack/features/classes/domain/logic/join_code.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('JoinCode.generate', () {
    test('6 characters from the readable alphabet (no 0/O/1/I)', () {
      final r = Random(42);
      for (var i = 0; i < 200; i++) {
        final code = JoinCode.generate(r);
        expect(RegExp(r'^[A-HJ-NP-Z2-9]{6}$').hasMatch(code), isTrue, reason: code);
      }
    });
  });

  group('JoinCode.normalize', () {
    test('keeps letters and digits, uppercase, max 6', () {
      expect(JoinCode.normalize(' mp-4k 9x77 '), 'MP4K9X');
    });
  });

  group('JoinCode QR payload (AI feature input)', () {
    test('round trip: the teacher QR gives back the same code', () {
      expect(JoinCode.fromQrPayload(JoinCode.toQrPayload('MP4K9X')), 'MP4K9X');
    });

    test('a bare 6-character code is accepted', () {
      expect(JoinCode.fromQrPayload('MP4K9X'), 'MP4K9X');
    });

    test('a random QR (website, Wi-Fi) is rejected, never sent to the server', () {
      expect(JoinCode.fromQrPayload('https://example.com'), isNull);
      expect(JoinCode.fromQrPayload('WIFI:S:Lab;T:WPA;P:secret;;'), isNull);
      expect(JoinCode.fromQrPayload('classtrack://join?code=BAD0'), isNull);
      expect(JoinCode.fromQrPayload(null), isNull);
    });
  });
}
