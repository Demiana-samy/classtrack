import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_record.dart';
import 'package:classtrack/features/classes/domain/entities/class_info.dart';
import 'package:classtrack/features/classes/domain/entities/student_info.dart';
import 'package:classtrack/features/classes/presentation/screens/class_details_screen.dart';
import 'package:classtrack/features/classes/presentation/screens/student_class_screen.dart';
import 'package:classtrack/features/materials/domain/entities/lecture_material.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';
import '../helpers/test_data.dart';

void main() {
  const mp = ClassInfo(id: 'c-mp', name: 'Mobile Programming', joinCode: 'MP4K9X');

  testWidgets('Teacher: lectures tab uploads a file, adds a link, deletes', (tester) async {
    final fakes = Fakes()..classes.classes = [mp];
    await pumpScreen(tester, const ClassDetailsScreen(classId: 'c-mp'),
        fakes: fakes, user: testTeacher);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lectures'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Upload file'));
    await tester.pumpAndSettle();
    expect(find.text('Lecture 1'), findsOneWidget);

    await tester.tap(find.text('Add link'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('link-title')), 'Slides');
    await tester.enterText(find.byKey(const Key('link-url')), 'nope');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a full link'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('link-url')), 'drive.google.com/x');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(fakes.materials.items.first.url, 'https://drive.google.com/x');

    await tester.tap(find.byTooltip('Delete lecture').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(fakes.materials.items.single.title, 'Lecture 1');
  });

  testWidgets('Teacher: one Excel file for the class, from the Sessions tab', (tester) async {
    final fakes = Fakes()
      ..classes.classes = [mp]
      ..classes.students = const [StudentInfo(id: 'a', name: 'Ahmed')]
      ..sessions.session = openSession().closed();
    await pumpScreen(tester, const ClassDetailsScreen(classId: 'c-mp'),
        fakes: fakes, user: testTeacher);
    await tester.pumpAndSettle();
    expect(find.text('attended 0/1'), findsOneWidget);
    await tester.tap(find.text('Sessions (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All sessions in one Excel file'));
    await tester.pumpAndSettle();
    expect(fakes.exporter.exported.single.sessions, hasLength(1));
  });

  testWidgets('Student: class page shows lectures and a friendly reminder', (tester) async {
    final fakes = Fakes()
      ..classes.classes = [mp]
      ..materials.items = const [
        LectureMaterial(
            id: 'm', classId: 'c-mp', title: 'Lecture 1', fileName: 'l1.pdf', size: 3, chunks: 1),
      ]
      ..attendance.records = const [
        AttendanceRecord(sessionId: 'a', studentId: 'stu-1', classId: 'c-mp', status: 'rejected'),
        AttendanceRecord(sessionId: 'b', studentId: 'stu-1', classId: 'c-mp', status: 'rejected'),
        AttendanceRecord(sessionId: 'c', studentId: 'stu-1', classId: 'c-mp', status: 'present'),
      ];
    await pumpScreen(tester, const StudentClassScreen(classId: 'c-mp'),
        fakes: fakes, user: testStudent);
    fakes.classes.studentClassIds.add(['c-mp']);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text("Let's get you back on track"), findsOneWidget);
    expect(find.text('Missed 2 of 3 sessions'), findsOneWidget);
    expect(find.byTooltip('Delete lecture'), findsNothing);

    await tester.tap(find.text('Lecture 1'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(fakes.files.saved, ['l1.pdf']);
    await tester.pumpWidget(const SizedBox());
  });

  test('links: only web addresses', () {
    expect(LectureMaterial.normalizeUrl(' drive.google.com/a '), 'https://drive.google.com/a');
    expect(LectureMaterial.normalizeUrl('javascript:alert(1)'), isNull);
    expect(LectureMaterial.normalizeUrl('ftp://x.com'), isNull);
    expect(LectureMaterial.normalizeUrl('hello'), isNull);
    expect(AppConstants.maxFileMegabytes, 10);
  });
}
