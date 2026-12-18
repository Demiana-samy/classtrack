import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_session.dart';
import 'package:classtrack/features/auth/domain/entities/app_user.dart';
import 'package:classtrack/features/quiz/domain/entities/quiz_question.dart';

/// Teacher position from the assignment example (30.0444, 31.2357).
const teacherLat = 30.0444;
const teacherLng = 31.2357;

const testStudent = AppUser(
  id: 'stu-1',
  name: 'Demiana Samy',
  email: 'demiana@university.edu',
  role: Roles.student,
  studentId: '20231234',
);

const testTeacher = AppUser(
  id: 'tea-1',
  name: 'Dr. Amany',
  email: 'amany@university.edu',
  role: Roles.teacher,
);

/// A session that is still open at [now] (started 28 s ago, 92 s left).
AttendanceSession openSession({
  String mode = Modes.punchIn,
  DateTime? now,
  int radius = 50,
  String status = 'active',
}) {
  final t = now ?? DateTime.now();
  return AttendanceSession(
    id: 'session-1',
    classId: 'c-mp',
    mode: mode,
    radius: radius,
    startTime: t.subtract(const Duration(seconds: 28)),
    expiryTime: t.add(const Duration(seconds: 92)),
    status: status,
    latitude: teacherLat,
    longitude: teacherLng,
  );
}

List<QuizQuestion> fiveQuestions({int correct = 0}) => List.generate(
      AppConstants.quizQuestionCount,
      (i) => QuizQuestion(
        text: 'Question ${i + 1}?',
        options: ['A${i + 1}', 'B${i + 1}', 'C${i + 1}', 'D${i + 1}'],
        correctIndex: correct,
      ),
    );
