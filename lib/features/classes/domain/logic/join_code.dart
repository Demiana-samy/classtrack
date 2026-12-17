import 'dart:math';

/// Join code rules, pure Dart (unit tested, no Firebase).
///
/// A code is 6 characters from a readable alphabet (no 0/O/1/I).
/// The teacher's QR code contains `classtrack://join?code=XXXXXX`.
class JoinCode {
  const JoinCode._();

  static const length = 6;
  static const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static const qrScheme = 'classtrack';

  /// New random code, generated with a secure random source.
  static String generate([Random? random]) {
    final r = random ?? Random.secure();
    return List.generate(length, (_) => alphabet[r.nextInt(alphabet.length)]).join();
  }

  /// Letters and digits only, uppercase, at most [length] characters.
  static String normalize(String raw) {
    final cleaned = raw.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
    return cleaned.length > length ? cleaned.substring(0, length) : cleaned;
  }

  /// Text to encode in the class QR code.
  static String toQrPayload(String code) => '$qrScheme://join?code=$code';

  /// Reads a join code from a scanned QR value.
  /// Accepts the ClassTrack link or a bare 6-character code; anything else is null,
  /// so a random QR (a website, a Wi-Fi code...) is never sent to the server.
  static String? fromQrPayload(String? raw) {
    if (raw == null) return null;
    final text = raw.trim();
    final uri = Uri.tryParse(text);
    if (uri != null && uri.scheme == qrScheme && uri.host == 'join') {
      final code = uri.queryParameters['code'] ?? '';
      return isValid(code) ? code : null;
    }
    return isValid(text) ? text : null;
  }

  static bool isValid(String code) =>
      code.length == length && code.split('').every(alphabet.contains);
}
