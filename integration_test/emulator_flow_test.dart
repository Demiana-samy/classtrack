import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/core/di/injection.dart';
import 'package:classtrack/features/attendance/domain/entities/geo_position.dart';
import 'package:classtrack/features/attendance/domain/repositories/attendance_repository.dart';
import 'package:classtrack/features/attendance/domain/repositories/session_repository.dart';
import 'package:classtrack/features/auth/domain/repositories/auth_repository.dart';
import 'package:classtrack/features/classes/domain/repositories/class_repository.dart';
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

  testWidgets('teacher registers on screen, student joins and punches in', (tester) async {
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
    final code = 'T${id % 100000}';
    final classId = await classes.createClass(
      name: 'IoT',
      semester: 'Fall',
      teacherId: teacher.id,
      joinCode: code,
    );
    const room = GeoPosition(latitude: 30.0444, longitude: 31.2357);
    final sessionId = await sl<SessionRepository>().startSession(
      classId: classId,
      mode: Modes.punchIn,
      center: room,
      radius: 50,
    );
    await auth.signOut();

    await auth.register(
      name: 'Test Student',
      email: 's$id@test.com',
      password: 'secret123',
      role: Roles.student,
      studentId: '2024',
    );
    expect((await classes.joinByCode(code)).classId, classId);
    final attendance = sl<AttendanceRepository>();
    final far = await attendance.submit(
      sessionId: sessionId,
      position: const GeoPosition(latitude: 30.06, longitude: 31.25),
    );
    expect(far.accepted, isFalse);
    final near = await attendance.submit(sessionId: sessionId, position: room);
    expect(near.accepted, isTrue);
  });
}
