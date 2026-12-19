import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_session.dart';
import 'package:classtrack/features/attendance/domain/logic/class_report.dart';
import 'package:classtrack/features/attendance/domain/logic/class_report_loader.dart';
import 'package:classtrack/features/attendance/domain/repositories/session_repository.dart';
import 'package:classtrack/features/classes/domain/entities/class_info.dart';
import 'package:classtrack/features/classes/domain/repositories/class_repository.dart';
import 'package:classtrack/features/classes/domain/entities/student_info.dart';
import 'package:classtrack/core/error/failures.dart';

enum ClassDetailsStatus { loading, ready, notFound, error }

class ClassDetailsState extends Equatable {
  const ClassDetailsState({
    this.status = ClassDetailsStatus.loading,
    this.info,
    this.students = const [],
    this.sessions = const [],
    this.report,
    this.error,
  });

  final ClassDetailsStatus status;
  final ClassInfo? info;
  final List<StudentInfo> students;
  final List<AttendanceSession> sessions;

  /// Attendance and grades of every student; null until it is loaded.
  final ClassReport? report;
  final String? error;

  ClassDetailsState copyWith({
    ClassDetailsStatus? status,
    ClassInfo? info,
    List<StudentInfo>? students,
    List<AttendanceSession>? sessions,
    ClassReport? report,
    String? error,
  }) =>
      ClassDetailsState(
        status: status ?? this.status,
        info: info ?? this.info,
        students: students ?? this.students,
        sessions: sessions ?? this.sessions,
        report: report ?? this.report,
        error: error ?? this.error,
      );

  @override
  List<Object?> get props => [status, info, students, sessions, report, error];
}

/// ViewModel of #6 Class Details: class info + join code, students tab, sessions tab.
class ClassDetailsViewModel extends Cubit<ClassDetailsState> {
  ClassDetailsViewModel(this._classes, this._sessions, this._report)
      : super(const ClassDetailsState());

  final ClassRepository _classes;
  final SessionRepository _sessions;
  final ClassReportLoader _report;
  StreamSubscription<List<StudentInfo>>? _studentsSub;
  StreamSubscription<List<AttendanceSession>>? _sessionsSub;

  String _classId = '';
  String _teacherId = '';
  String? _reportKey;

  /// Reads the records again only when a session ended or a student joined.
  Future<void> refreshReport() async {
    if (isClosed) return;
    final now = DateTime.now();
    final key = [
      for (final s in state.sessions)
        if (!s.isOpenAt(now)) s.id,
      '|',
      for (final s in state.students) s.id,
    ].join(',');
    if (key == _reportKey || state.students.isEmpty) return;
    _reportKey = key;
    try {
      final report = await _report.load(classId: _classId, teacherId: _teacherId);
      if (!isClosed) emit(state.copyWith(report: report));
    } catch (_) {
      _reportKey = null; // the page still works; tried again on the next change
    }
  }

  /// One Excel file with every session of the class.
  Future<String?> exportExcel() => _report.exportExcel(
        classId: _classId,
        teacherId: _teacherId,
        className: state.info?.name ?? '',
      );

  Future<void> init(String classId, {required String teacherId}) async {
    _classId = classId;
    _teacherId = teacherId;
    try {
      final info = await _classes.fetchClassInfo(classId);
      if (isClosed) return;
      if (info == null) {
        emit(const ClassDetailsState(status: ClassDetailsStatus.notFound));
        return;
      }
      emit(state.copyWith(status: ClassDetailsStatus.ready, info: info));
    } on AppFailure {
      _fail();
      return;
    }
    _studentsSub = _classes.watchClassStudents(classId).listen(
      (list) {
        if (!isClosed) emit(state.copyWith(students: list));
        refreshReport();
      },
      onError: (_) => _fail(),
    );
    _sessionsSub = _sessions.watchClassSessions(classId).listen(
      (list) {
        if (!isClosed) emit(state.copyWith(sessions: list));
        refreshReport();
      },
      onError: (_) => _fail(),
    );
  }

  void _fail() {
    if (isClosed) return;
    emit(state.copyWith(
      status: ClassDetailsStatus.error,
      error: 'Could not load this class. Check your connection.',
    ));
  }

  @override
  Future<void> close() async {
    await _studentsSub?.cancel();
    await _sessionsSub?.cancel();
    return super.close();
  }
}
