import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_session.dart';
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
    this.error,
  });

  final ClassDetailsStatus status;
  final ClassInfo? info;
  final List<StudentInfo> students;
  final List<AttendanceSession> sessions;
  final String? error;

  ClassDetailsState copyWith({
    ClassDetailsStatus? status,
    ClassInfo? info,
    List<StudentInfo>? students,
    List<AttendanceSession>? sessions,
    String? error,
  }) =>
      ClassDetailsState(
        status: status ?? this.status,
        info: info ?? this.info,
        students: students ?? this.students,
        sessions: sessions ?? this.sessions,
        error: error ?? this.error,
      );

  @override
  List<Object?> get props => [status, info, students, sessions, error];
}

/// ViewModel of #6 Class Details: class info + join code, students tab, sessions tab.
class ClassDetailsViewModel extends Cubit<ClassDetailsState> {
  ClassDetailsViewModel(this._classes, this._sessions) : super(const ClassDetailsState());

  final ClassRepository _classes;
  final SessionRepository _sessions;
  StreamSubscription<List<StudentInfo>>? _studentsSub;
  StreamSubscription<List<AttendanceSession>>? _sessionsSub;

  Future<void> init(String classId) async {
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
      },
      onError: (_) => _fail(),
    );
    _sessionsSub = _sessions.watchClassSessions(classId).listen(
      (list) {
        if (!isClosed) emit(state.copyWith(sessions: list));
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
