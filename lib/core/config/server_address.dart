import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

/// Where the phone finds the laptop that runs the Firebase emulators.
/// Only used by the test APK (`USE_EMULATOR=true`), never on the web.
class ServerAddress {
  static const _key = 'emulator_host';

  /// How the Android emulator reaches the laptop it runs on.
  static const androidEmulatorHost = '10.0.2.2';

  static final _ipv4 = RegExp(r'^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$');

  /// Trims [input] and returns it if it is an IPv4 address, else null.
  static String? parse(String input) {
    final host = input.trim();
    final match = _ipv4.firstMatch(host);
    if (match == null) return null;
    final valid = [1, 2, 3, 4].every((i) => int.parse(match.group(i)!) <= 255);
    return valid ? host : null;
  }

  static Future<String?> load() async => (await SharedPreferences.getInstance()).getString(_key);

  static Future<void> save(String host) async =>
      (await SharedPreferences.getInstance()).setString(_key, host);

  /// True when all three emulators (Auth, Firestore, Functions) answer on [host].
  static Future<bool> isReachable(String host) async {
    final results = await Future.wait([9099, 8080, 5001].map((port) async {
      try {
        final socket = await Socket.connect(host, port, timeout: const Duration(seconds: 3));
        socket.destroy();
        return true;
      } on SocketException {
        return false;
      }
    }));
    return results.every((ok) => ok);
  }

  /// The saved address if the laptop still answers there (its IP changes
  /// between networks), else null.
  static Future<String?> findWorking() async {
    for (final host in [await load(), androidEmulatorHost]) {
      if (host != null && await isReachable(host)) return host;
    }
    return null;
  }
}
