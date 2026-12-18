import 'package:flutter_test/flutter_test.dart';
import 'package:classtrack/core/config/server_address.dart';
import 'package:classtrack/core/widgets/server_address_app.dart';
import 'package:flutter/material.dart';

void main() {
  test('parse accepts only IPv4 addresses', () {
    expect(ServerAddress.parse(' 192.168.1.6 '), '192.168.1.6');
    expect(ServerAddress.parse('192.168.1'), isNull);
    expect(ServerAddress.parse('192.168.1.300'), isNull);
    expect(ServerAddress.parse('laptop'), isNull);
  });

  testWidgets('shows a message when the laptop does not answer, then connects', (tester) async {
    var online = false;
    String? connected;
    await tester.pumpWidget(ServerAddressApp(
      isReachable: (_) async => online,
      onConnected: (host) async => connected = host,
    ));

    await tester.enterText(find.byType(TextFormField), '192.168.1.6');
    await tester.tap(find.text('Connect'));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('Could not reach the laptop'), findsOneWidget);
    expect(connected, isNull);

    online = true;
    await tester.tap(find.text('Connect'));
    await tester.pump();
    expect(connected, '192.168.1.6');
  });
}
