import 'dart:convert';

import 'package:classtrack/core/backend/backend_api.dart';
import 'package:classtrack/core/error/error_messages.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  HttpBackendApi api(http.Response Function(http.Request) reply) => HttpBackendApi(
        () async => 'token-123',
        baseUrl: 'https://example.test',
        client: MockClient((req) async => reply(req)),
      );

  test('sends the data with the ID token and returns the result', () async {
    late http.Request sent;
    final res = await api((req) {
      sent = req;
      return http.Response(jsonEncode({'result': {'sessionId': 's1'}}), 200);
    }).call('startSession', {'classId': 'c1'});

    expect(res['sessionId'], 's1');
    expect(sent.url.toString(), 'https://example.test/api/startSession');
    expect(sent.headers['authorization'], 'Bearer token-123');
    expect(jsonDecode(sent.body), {'data': {'classId': 'c1'}});
  });

  test('server errors keep their code and message', () async {
    final call = api((_) => http.Response(
        jsonEncode({'error': {'code': 'already-exists', 'message': 'busy'}}), 409));
    expect(
      () => call.call('startSession', {}),
      throwsA(isA<BackendException>().having((e) => e.code, 'code', 'already-exists')),
    );
    expect(ErrorMessages.fromServer('already-exists', 'busy'),
        'A session is already running for this class.');
  });

  test('a network failure becomes "unavailable"', () async {
    final call = HttpBackendApi(() async => null,
        baseUrl: 'https://example.test',
        client: MockClient((_) async => throw http.ClientException('offline')));
    expect(() => call.call('joinClass', {}),
        throwsA(isA<BackendException>().having((e) => e.code, 'code', 'unavailable')));
  });
}
