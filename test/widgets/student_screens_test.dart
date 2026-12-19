import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_record.dart';
import 'package:classtrack/features/attendance/presentation/widgets/history_widgets.dart';
import 'package:classtrack/features/classes/presentation/screens/student_class_screen.dart';
import 'package:classtrack/features/auth/presentation/screens/profile_screen.dart';
import 'package:classtrack/features/classes/domain/entities/class_info.dart';
import 'package:classtrack/features/classes/presentation/screens/join_class_screen.dart';
import 'package:classtrack/features/classes/presentation/screens/student_home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';
import '../helpers/test_data.dart';

void main() {
  late Fakes fakes;
  setUp(() => fakes = Fakes());

  testWidgets('Profile shows my name and student ID (for report screenshots)', (tester) async {
    await pumpScreen(tester, const ProfileScreen(), fakes: fakes, user: testStudent);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-name')), findsOneWidget);
    expect(find.text('Demiana Samy'), findsNWidgets(2));
    expect(find.text('20231234'), findsOneWidget);
    expect(find.text('Student'), findsOneWidget);

    await tester.tap(find.text('Log out'));
    await tester.pump();
    expect(fakes.auth.signOutCalls, 1);
  });

  testWidgets('Join Class: typing the code joins; a QR scan button is offered', (tester) async {
    fakes.classes.validCodes = {'MP4K9X': const ClassInfo(id: 'c-mp', name: 'Mobile Programming')};
    await pumpScreen(tester, const JoinClassScreen(), fakes: fakes, user: testStudent);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('scan-qr-button')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('join-code-field')), 'mp4k9x');
    await tester.pump();
    await tester.tap(find.text('Join class'));
    await tester.pumpAndSettle();
    expect(fakes.classes.joinedCodes, ['MP4K9X']);
    expect(find.text('Joined Mobile Programming'), findsOneWidget);
  });

  testWidgets('Join Class: a wrong code shows the server message', (tester) async {
    await pumpScreen(tester, const JoinClassScreen(), fakes: fakes, user: testStudent);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('join-code-field')), 'ZZZZZZ');
    await tester.pump();
    await tester.tap(find.text('Join class'));
    await tester.pumpAndSettle();
    expect(find.text('That class code is not valid.'), findsOneWidget);
  });

  testWidgets('Student Home: the "Session active" banner appears when the teacher starts one',
      (tester) async {
    fakes.classes.classes = const [ClassInfo(id: 'c-mp', name: 'Mobile Programming')];
    await pumpScreen(tester, const StudentHomeScreen(), fakes: fakes, user: testStudent);
    fakes.classes.studentClassIds.add(['c-mp']);
    await tester.pump();
    await tester.pump();
    fakes.sessions.activeStream.add([]);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('No active session'), findsOneWidget);

    fakes.sessions.activeStream.add([openSession()]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300)); // mid-transition: both visible
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300)); // old child removed
    expect(find.text('Session active'), findsOneWidget);
    expect(find.textContaining('No active session'), findsNothing);
    await tester.pumpWidget(const SizedBox()); // stop the ticker + pulse
  });

  testWidgets('Tapping a class opens it: its running quiz and only its own history',
      (tester) async {
    fakes.classes.classes = const [
      ClassInfo(id: 'c-mp', name: 'Mobile Programming'),
      ClassInfo(id: 'c-iot', name: 'IoT'),
    ];
    fakes.attendance.records = const [
      AttendanceRecord(
          sessionId: 'a', studentId: 'stu-1', classId: 'c-mp', status: 'present', distance: 18),
      AttendanceRecord(
          sessionId: 'b', studentId: 'stu-1', classId: 'c-iot', status: 'rejected', distance: 183),
    ];
    Future<void> feed() async {
      fakes.classes.studentClassIds.add(['c-mp', 'c-iot']);
      await tester.pump();
      await tester.pump();
      fakes.sessions.activeStream.add([openSession(mode: Modes.quiz)]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
    }

    await pumpScreen(tester, const StudentHomeScreen(), fakes: fakes, user: testStudent);
    await feed();
    await tester.ensureVisible(find.text('IoT'));
    await tester.tap(find.text('Mobile Programming').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await feed();

    final page = find.byType(StudentClassScreen);
    Finder inPage(Finder f) => find.descendant(of: page, matching: f);
    expect(inPage(find.text('Quiz session active')), findsOneWidget);
    expect(inPage(find.byType(HistoryEntryCard)), findsOneWidget);
    expect(inPage(find.textContaining('183 m')), findsNothing);

    fakes.sessions.activeStream.add([]); // the teacher ended it
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(inPage(find.text('No session or quiz is running now.')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
