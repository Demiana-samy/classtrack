import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/core/di/injection.dart';
import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_reasons.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_result.dart';
import 'package:classtrack/features/attendance/domain/entities/geo_position.dart';
import 'package:classtrack/features/attendance/domain/repositories/attendance_repository.dart';
import 'package:classtrack/features/attendance/domain/repositories/session_repository.dart';
import 'package:classtrack/features/auth/domain/repositories/auth_repository.dart';
import 'package:classtrack/features/classes/domain/repositories/class_repository.dart';
import 'package:classtrack/features/quiz/domain/entities/quiz_question.dart';
import 'package:classtrack/main.dart' as app;

/// Runs on an Android device against the local Firebase emulators:
/// flutter test integration_test --dart-define=USE_EMULATOR=true
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 120; i++) {
      await tester.pump(const Duration(milliseconds: 250));
      if (finder.evaluate().isNotEmpty) return;
    }
    fail('Timed out waiting for $finder');
  }

  testWidgets('teacher registers on screen, student joins and takes the quiz', (tester) async {
    final id = DateTime.now().millisecondsSinceEpoch;
    await app.main();

    // Register a teacher through the real screens.
    final create = find.textContaining('Create account');
    await waitFor(tester, create);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(create.last);
    await waitFor(tester, find.text('Register'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Teacher'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(find.widgetWithText(TextFormField, 'Full name'), 'Test Teacher');
    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 't$id@test.com');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'secret123');
    await tester.tap(find.text('Register'));
    await waitFor(tester, find.text('My classes'));

    // The rest goes through the same repositories the screens use.
    final auth = sl<AuthRepository>();
    final classes = sl<ClassRepository>();
    final teacher = (await auth.fetchCurrentUser())!;
    expect(teacher.role, Roles.teacher);
    final code = 'T${'$id'.substring('$id'.length - 5)}';
    final classId = await classes.createClass(
      name: 'IoT',
      semester: 'Fall',
      teacherId: teacher.id,
      joinCode: code,
    );
    const room = GeoPosition(latitude: 30.0444, longitude: 31.2357);
    const key = [0, 1, 2, 3, 0];
    final sessions = sl<SessionRepository>();
    final sessionId = await sessions.startSession(
      classId: classId,
      mode: Modes.quiz,
      center: room,
      radius: 50,
      questions: [
        for (final (i, correct) in key.indexed)
          QuizQuestion(
            text: 'Question ${i + 1}?',
            options: const ['A', 'B', 'C', 'D'],
            correctIndex: correct,
          ),
      ],
    );
    final session = (await sessions.fetchSession(sessionId))!;
    expect(session.expiryTime.difference(session.startTime), const Duration(minutes: 2));
    await auth.signOut();

    final student = await auth.register(
      name: 'Test Student',
      email: 's$id@test.com',
      password: 'secret123',
      role: Roles.student,
      studentId: '2024',
    );
    final attendance = sl<AttendanceRepository>();
    const answers = [0, 1, 2, 3, 3]; // 4 of 5 correct
    Future<AttendanceResult> attempt(GeoPosition position) =>
        attendance.submit(sessionId: sessionId, position: position, answers: answers);

    expect((await attempt(room)).reason, AttendanceReasons.notEnrolled);
    await expectLater(classes.joinByCode('WRONG2'), throwsA(isA<AppFailure>()));
    expect((await classes.joinByCode(code)).classId, classId);
    expect(await sessions.fetchQuizQuestions(sessionId), hasLength(5));

    final far = await attempt(const GeoPosition(latitude: 30.06, longitude: 31.25));
    expect(far.reason, AttendanceReasons.outOfRange);
    expect((await attempt(room)).accepted, isTrue);
    expect((await attempt(room)).reason, AttendanceReasons.alreadyAttended);
    final mine = (await attendance.fetchStudentRecords(student.id)).single;
    expect(mine.quizScore, isNull, reason: 'no score while the session is open');
    await auth.signOut();

    // The teacher ends the session and the score appears for both of them.
    await auth.signIn('t$id@test.com', 'secret123');
    await sessions.closeSession(sessionId);
    final results = await attendance.fetchSessionRecords(sessionId, teacherId: teacher.id);
    expect(results.single.status, 'present');
    expect(results.single.quizScore, 4);
    final saved = await FirebaseFirestore.instance
        .doc('${Col.records}/${sessionId}_${student.id}')
        .get();
    expect(saved.data()!['quizScore'], 4);
    await auth.signOut();
    await auth.signIn('s$id@test.com', 'secret123');
    expect((await attendance.fetchStudentRecords(student.id)).single.quizScore, 4);
  });
}
