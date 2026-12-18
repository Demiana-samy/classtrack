import 'dart:convert';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:http/http.dart' as http;

/// Where the server checks run: `startSession`, `submitAttendance`, `joinClass`.
///
/// The real app calls the Vercel backend (backend/), which is free with no card.
/// Emulator mode (`USE_EMULATOR=true`) keeps using the Cloud Functions emulator.
abstract class BackendApi {
  Future<Map<String, dynamic>> call(String name, Map<String, dynamic> data);
}

/// Error from the server, with the same codes Cloud Functions uses
/// (`invalid-argument`, `permission-denied`, ...).
class BackendException implements Exception {
  BackendException(this.code, [this.message]);
  final String code;
  final String? message;

  @override
  String toString() => 'BackendException($code, $message)';
}

/// Base URL of the Vercel deployment. Override with --dart-define=API_BASE_URL=...
const String apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://classtrack-backend-iota.vercel.app',
);

class HttpBackendApi implements BackendApi {
  /// [idToken] returns the signed-in user's Firebase ID token (null if signed out).
  HttpBackendApi(this._idToken, {http.Client? client, String baseUrl = apiBaseUrl})
      : _client = client ?? http.Client(),
        _baseUrl = baseUrl;

  final Future<String?> Function() _idToken;
  final http.Client _client;
  final String _baseUrl;

  @override
  Future<Map<String, dynamic>> call(String name, Map<String, dynamic> data) async {
    final token = await _idToken();
    final http.Response res;
    try {
      res = await _client
          .post(
            Uri.parse('$_baseUrl/api/$name'),
            headers: {
              'content-type': 'application/json',
              if (token != null) 'authorization': 'Bearer $token',
            },
            body: jsonEncode({'data': data}),
          )
          .timeout(const Duration(seconds: 30));
    } catch (_) {
      throw BackendException('unavailable');
    }

    Map<String, dynamic>? body;
    try {
      body = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      body = null;
    }
    final error = body?['error'];
    if (error is Map) {
      throw BackendException(error['code'] as String? ?? 'internal', error['message'] as String?);
    }
    if (res.statusCode == 404) throw BackendException('not-found');
    if (res.statusCode != 200 || body == null) throw BackendException('internal');
    return Map<String, dynamic>.from(body['result'] as Map);
  }
}

class FunctionsBackendApi implements BackendApi {
  FunctionsBackendApi(this._functions);
  final FirebaseFunctions _functions;

  @override
  Future<Map<String, dynamic>> call(String name, Map<String, dynamic> data) async {
    final res = await _functions.httpsCallable(name).call(data);
    return Map<String, dynamic>.from(res.data as Map);
  }
}
