import 'package:classtrack/features/attendance/domain/entities/geo_position.dart';
import 'package:classtrack/features/attendance/domain/entities/location_failure.dart';
import 'package:classtrack/features/attendance/presentation/screens/active_session_screen.dart';
import 'package:classtrack/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_repositories.dart';
import '../helpers/test_app.dart';
import '../helpers/test_data.dart';

/// The countdown ring keeps animating, so these tests pump fixed durations
/// instead of `pumpAndSettle`.
void main() {
  late Fakes fakes;

  setUp(() {
    fakes = Fakes()..sessions.session = openSession();
  });

  Future<void> open(WidgetTester tester) async {
    await pumpScreen(tester, const ActiveSessionScreen(sessionId: 'session-1'),
        fakes: fakes, user: testStudent);
    await tester.pump(); // session stream
    await tester.pump(const Duration(milliseconds: 500)); // GPS + animations
  }

  Color buttonColor(WidgetTester tester) {
    final box = tester.widget<AnimatedContainer>(find.byKey(const Key('punch-button')));
    return (box.decoration! as BoxDecoration).color!;
  }

  testWidgets('shows countdown, PUNCH IN and the distance to the teacher', (tester) async {
    await open(tester);
    expect(find.text('Session active'), findsOneWidget);
    expect(find.text('PUNCH IN'), findsOneWidget);
    expect(find.byKey(const Key('countdown-label')), findsOneWidget);
    expect(find.textContaining('m from your teacher'), findsOneWidget);
    expect(buttonColor(tester), AppColors.primary);
  });

  testWidgets('shows "Outside allowed area" when the fake repository rejects the attempt',
      (tester) async {
    fakes.attendance.result = FakeAttendanceRepository.outOfRange;
    await open(tester);

    await tester.tap(find.text('PUNCH IN'));
    await tester.pump(); // submit
    await tester.pump(const Duration(milliseconds: 500)); // AnimatedContainer -> red
    expect(find.text('REJECTED'), findsOneWidget);
    expect(buttonColor(tester), AppColors.danger);

    await tester.pump(const Duration(milliseconds: 600)); // result screen opens
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('Not accepted'), findsOneWidget);
    expect(find.textContaining('Outside allowed area'), findsOneWidget);
    expect(find.text('You are 183 m away.'), findsOneWidget);
  });

  testWidgets('accepted: the PUNCH IN button turns green (implicit animation)', (tester) async {
    await open(tester);
    await tester.tap(find.text('PUNCH IN'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('ACCEPTED'), findsOneWidget);
    expect(buttonColor(tester), AppColors.success);
    expect(fakes.attendance.submits, hasLength(1));
    await tester.pump(const Duration(milliseconds: 600)); // result screen opens
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('Accepted'), findsOneWidget);
  });

  testWidgets('far away: the distance card warns before tapping', (tester) async {
    fakes.location.position =
        const GeoPosition(latitude: teacherLat + 0.002, longitude: teacherLng);
    await open(tester);
    expect(find.textContaining('Outside allowed area'), findsOneWidget);
  });

  testWidgets('GPS off: a clear message and an "Open settings" button, no crash', (tester) async {
    fakes.location.failure = const LocationFailure(
        'Location is turned off. Please enable GPS.', LocationProblem.serviceOff);
    await open(tester);
    expect(find.text('Location is turned off. Please enable GPS.'), findsOneWidget);
    await tester.tap(find.text('Open settings'));
    await tester.pump();
    expect(fakes.location.opened, [LocationProblem.serviceOff]);
    await tester.pumpWidget(const SizedBox()); // dispose timers
  });
}
