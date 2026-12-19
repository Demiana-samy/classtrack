import 'package:classtrack/features/materials/domain/entities/lecture_material.dart';
import 'package:classtrack/features/materials/domain/repositories/device_files.dart';
import 'package:classtrack/features/materials/domain/repositories/material_repository.dart';
// Hand-written fake repositories (assignment P7).
//
// They implement the same domain interfaces as the Firebase repositories, so a
// ViewModel cannot tell the difference. Tests set what the fake returns and
// then check what the ViewModel did (calls are recorded).
import 'dart:async';

import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_record.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_result.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_session.dart';
import 'package:classtrack/features/attendance/domain/entities/geo_position.dart';
import 'package:classtrack/features/attendance/domain/entities/location_failure.dart';
import 'package:classtrack/features/attendance/domain/logic/class_report.dart';
import 'package:classtrack/features/attendance/domain/repositories/attendance_repository.dart';
import 'package:classtrack/features/attendance/domain/repositories/location_repository.dart';
import 'package:classtrack/features/attendance/domain/repositories/results_exporter.dart';
import 'package:classtrack/features/attendance/domain/repositories/session_repository.dart';
import 'package:classtrack/features/auth/domain/entities/app_user.dart';
import 'package:classtrack/features/auth/domain/repositories/auth_repository.dart';
import 'package:classtrack/features/classes/domain/entities/class_info.dart';
import 'package:classtrack/features/classes/domain/entities/join_result.dart';
import 'package:classtrack/features/classes/domain/entities/student_info.dart';
import 'package:classtrack/features/classes/domain/repositories/class_repository.dart';
import 'package:classtrack/features/quiz/domain/entities/quiz_question.dart';

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.current});

  AppUser? current;

  /// When set, signIn / register throw it.
  AppFailure? failure;
  int signOutCalls = 0;

  @override
  Future<AppUser?> fetchCurrentUser() async => current;

  @override
  Future<AppUser> signIn(String email, String password) async {
    if (failure != null) throw failure!;
    return current ??= AppUser(id: 'u1', name: 'Test User', email: email, role: 'student');
  }

  @override
  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
    required String role,
    String? studentId,
  }) async {
    if (failure != null) throw failure!;
    return current = AppUser(id: 'u1', name: name, email: email, role: role, studentId: studentId);
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    current = null;
  }
}

class FakeClassRepository implements ClassRepository {
  List<ClassInfo> classes = [];
  List<StudentInfo> students = [];
  Map<String, DateTime?> joinDates = {};

  /// Codes the fake server accepts.
  Map<String, ClassInfo> validCodes = {};
  final joinedCodes = <String>[];
  final created = <String>[];

  final studentClassIds = StreamController<List<String>>.broadcast();

  @override
  Future<String> createClass({
    required String name,
    required String semester,
    required String teacherId,
    required String joinCode,
  }) async {
    created.add(joinCode);
    return 'new-class';
  }

  @override
  Stream<List<ClassInfo>> watchTeacherClasses(String teacherId) => Stream.value(classes);

  @override
  Future<int> fetchStudentCount(String classId) async => students.length;

  @override
  Stream<List<StudentInfo>> watchClassStudents(String classId) => Stream.value(students);

  @override
  Future<List<StudentInfo>> fetchClassStudents(String classId) async => students;

  @override
  Future<ClassInfo?> fetchClassInfo(String classId) async {
    for (final c in classes) {
      if (c.id == classId) return c;
    }
    return null;
  }

  @override
  Future<JoinResult> joinByCode(String code) async {
    joinedCodes.add(code);
    final c = validCodes[code];
    if (c == null) throw const AppFailure('That class code is not valid.');
    return JoinResult(classId: c.id, className: c.name, alreadyJoined: false);
  }

  @override
  Stream<List<String>> watchStudentClassIds(String studentId) => studentClassIds.stream;

  @override
  Future<Map<String, DateTime?>> fetchStudentJoinDates(String studentId) async => joinDates;
}

class FakeSessionRepository implements SessionRepository {
  final sessionStream = StreamController<AttendanceSession?>.broadcast();
  final activeStream = StreamController<List<AttendanceSession>>.broadcast();

  AttendanceSession? session;
  List<QuizQuestion> questions = [];
  final startCalls =
      <({String classId, String mode, GeoPosition center, int radius, int quizCount})>[];
  int closeCalls = 0;
  AppFailure? startFailure;

  @override
  Future<String> startSession({
    required String classId,
    required String mode,
    required GeoPosition center,
    required int radius,
    List<QuizQuestion>? questions,
  }) async {
    if (startFailure != null) throw startFailure!;
    startCalls.add((
      classId: classId,
      mode: mode,
      center: center,
      radius: radius,
      quizCount: questions?.length ?? 0,
    ));
    return 'session-1';
  }

  /// Emits the current [session] first, then whatever the test pushes.
  @override
  Stream<AttendanceSession?> watchSession(String sessionId) async* {
    yield session;
    yield* sessionStream.stream;
  }

  @override
  Future<AttendanceSession?> fetchSession(String sessionId) async => session;

  @override
  Stream<List<AttendanceSession>> watchActiveSessions(List<String> classIds) => activeStream.stream;

  @override
  Stream<List<AttendanceSession>> watchClassSessions(String classId) =>
      Stream.value(session == null ? const [] : [session!]);

  @override
  Future<List<AttendanceSession>> fetchSessionHistory(String classId) async =>
      session == null ? const [] : [session!];

  @override
  Future<List<QuizQuestion>> fetchQuizQuestions(String sessionId) async => questions;

  @override
  Future<void> closeSession(String sessionId) async => closeCalls++;
}

class FakeAttendanceRepository implements AttendanceRepository {
  FakeAttendanceRepository({this.result = accepted});

  static const accepted = AttendanceResult(
    accepted: true,
    status: 'present',
    distance: 23,
    radius: 50,
  );
  static const outOfRange = AttendanceResult(
    accepted: false,
    status: 'rejected',
    reason: 'out_of_range',
    distance: 183,
    radius: 50,
  );

  /// What the "server" answers.
  AttendanceResult result;
  AppFailure? failure;
  final submits = <({String sessionId, GeoPosition position, List<int>? answers})>[];

  final recordsStream = StreamController<List<AttendanceRecord>>.broadcast();
  List<AttendanceRecord> records = [];

  @override
  Future<AttendanceResult> submit({
    required String sessionId,
    required GeoPosition position,
    List<int>? answers,
  }) async {
    submits.add((sessionId: sessionId, position: position, answers: answers));
    if (failure != null) throw failure!;
    return result;
  }

  @override
  Stream<List<AttendanceRecord>> watchSessionRecords(String sessionId,
          {required String teacherId}) =>
      recordsStream.stream;

  @override
  Future<List<AttendanceRecord>> fetchSessionRecords(String sessionId,
          {required String teacherId}) async =>
      records;

  @override
  Future<List<AttendanceRecord>> fetchClassRecords(String classId,
          {required String teacherId}) async =>
      records;

  @override
  Future<List<AttendanceRecord>> fetchStudentRecords(String studentId) async => records;
}

class FakeLocationRepository implements LocationRepository {
  FakeLocationRepository(
      {this.position = const GeoPosition(latitude: 30.0444, longitude: 31.2357)});

  GeoPosition position;

  /// When set, currentPosition throws it (GPS off, permission denied...).
  LocationFailure? failure;
  int calls = 0;
  final opened = <LocationProblem>[];

  @override
  Future<GeoPosition> currentPosition() async {
    calls++;
    if (failure != null) throw failure!;
    return position;
  }

  @override
  Future<void> openSettings(LocationProblem problem) async => opened.add(problem);
}

class FakeResultsExporter implements ResultsExporter {
  /// False = the teacher cancelled.
  bool saved = true;
  AppFailure? failure;
  final exported = <ClassReport>[];

  @override
  Future<bool> saveExcel(ClassReport report, {required String className}) async {
    if (failure != null) throw failure!;
    exported.add(report);
    return saved;
  }
}

class FakeMaterialRepository implements MaterialRepository {
  List<LectureMaterial> items = [];
  final _stream = StreamController<List<LectureMaterial>>.broadcast();
  AppFailure? failure;

  void _add(LectureMaterial m) {
    if (failure != null) throw failure!;
    items = [m, ...items];
    _stream.add(items);
  }

  @override
  Stream<List<LectureMaterial>> watch(String classId) async* {
    yield items;
    yield* _stream.stream;
  }

  @override
  Future<void> addFile({
    required String classId,
    required String title,
    required PickedFile file,
    void Function(double)? onProgress,
  }) async {
    onProgress?.call(1);
    _add(LectureMaterial(
      id: 'm${items.length}',
      classId: classId,
      title: title,
      fileName: file.name,
      size: file.bytes.length,
      chunks: 1,
    ));
  }

  @override
  Future<void> addLink({
    required String classId,
    required String title,
    required String url,
  }) async =>
      _add(LectureMaterial(id: 'm${items.length}', classId: classId, title: title, url: url));

  @override
  Future<PickedFile> download(LectureMaterial material) async =>
      PickedFile(name: material.fileName, bytes: const [1, 2, 3]);

  @override
  Future<void> delete(LectureMaterial material) async {
    items = items.where((m) => m.id != material.id).toList();
    _stream.add(items);
  }
}

class FakeDeviceFiles implements DeviceFiles {
  PickedFile? picked = const PickedFile(name: 'Lecture 1.pdf', bytes: [1, 2, 3]);
  final saved = <String>[];
  final opened = <String>[];

  @override
  Future<PickedFile?> pick() async => picked;

  @override
  Future<bool> save(PickedFile file) async {
    saved.add(file.name);
    return true;
  }

  @override
  Future<void> openLink(String url) async => opened.add(url);
}
