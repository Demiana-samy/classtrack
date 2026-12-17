import 'package:classtrack/core/widgets/countdown_ring.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_record.dart';
import 'package:classtrack/features/attendance/presentation/screens/live_dashboard_screen.dart';
import 'package:classtrack/features/classes/domain/entities/student_info.dart';
import 'package:classtrack/features/classes/presentation/widgets/join_code_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../helpers/test_app.dart';
import '../helpers/test_data.dart';

void main() {
  testWidgets('Live Dashboard counts students as the stream updates (FR8)', (tester) async {
    final fakes = Fakes()
      ..sessions.session = openSession()
      ..classes.students = const [
        StudentInfo(id: 'a', name: 'Ahmed'),
        StudentInfo(id: 's', name: 'Sara'),
      ];
    await pumpScreen(tester, const LiveDashboardScreen(sessionId: 'session-1'),
        fakes: fakes, user: testTeacher);
    await tester.pump();
    await tester.pump();
    fakes.attendance.recordsStream.add([
      const AttendanceRecord(
          sessionId: 'session-1', studentId: 'a', classId: 'c-mp', status: 'present', distance: 18),
    ]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700)); // AnimatedCount
    expect(find.text('1'), findsOneWidget);
    expect(find.text('/ 2 present'), findsOneWidget);
    expect(find.text('Ahmed'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Join code card shows the class QR for the AI scan', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: JoinCodeCard(code: 'MP4K9X'))));
    await tester.tap(find.byKey(const Key('show-qr-button')));
    await tester.pumpAndSettle();
    expect(find.byType(QrImageView), findsOneWidget);
  });

  testWidgets('Countdown ring: explicit animation shrinks smoothly and disposes', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: CountdownRing(remaining: Duration(seconds: 60), total: Duration(seconds: 120)),
    ));
    final painter = find.descendant(
      of: find.byType(CountdownRing),
      matching: find.byType(CustomPaint),
    );
    expect(painter, findsWidgets);
    expect(find.text('01:00'), findsOneWidget);
    await tester.pump(const Duration(seconds: 30)); // halfway through the animation
    await tester.pumpWidget(const SizedBox()); // controller.dispose() must not throw
  });
}
