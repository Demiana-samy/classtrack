import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:classtrack/features/classes/domain/repositories/class_repository.dart';
import 'package:classtrack/features/classes/domain/entities/student_info.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_record.dart';
import 'package:classtrack/features/attendance/domain/repositories/attendance_repository.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_session.dart';
import 'package:classtrack/features/attendance/domain/repositories/session_repository.dart';
import 'package:classtrack/core/error/failures.dart';

enum LiveStatus { loading, ready, notFound, error }

class LiveDashboardState extends Equatable {
  const LiveDashboardState({
    this.status = LiveStatus.loading,
    this.session,
    this.className,
    this.students = const [],
    this.records = const [],
    required this.now,
    this.isEnding = false,
    this.error,
  });

  final LiveStatus status;
  final AttendanceSession? session;
  final String? className;
  final List<StudentInfo> students;
  final List<AttendanceRecord> records;
  final DateTime now;
  final bool isEnding;
  final String? error;

  bool get isOpen => session != null && session!.isOpenAt(now);
  Duration get remaining => session?.remainingAt(now) ?? Duration.zero;

  int get presentCount => records.where((r) => r.status == 'present').length;
  int get enrolledCount => students.length;

  String nameOf(String studentId) {
    for (final s in students) {
      if (s.id == studentId) return s.name;
    }
    return 'Student';
  }

  /// Newest attempt first, absent rows hidden (they only appear after closing).
  List<AttendanceRecord> get attempts => records.where((r) => r.status != 'absent').toList()
    ..sort((a, b) => (b.timestamp ?? DateTime(0)).compareTo(a.timestamp ?? DateTime(0)));

  LiveDashboardState copyWith({
    LiveStatus? status,
    AttendanceSession? session,
    String? className,
    List<StudentInfo>? students,
    List<AttendanceRecord>? records,
    DateTime? now,
    bool? isEnding,
    String? Function()? error,
  }) =>
      LiveDashboardState(
        status: status ?? this.status,
        session: session ?? this.session,
        className: className ?? this.className,
        students: students ?? this.students,
        records: records ?? this.records,
        now: now ?? this.now,
        isEnding: isEnding ?? this.isEnding,
        error: error != null ? error() : this.error,
      );

  @override
  List<Object?> get props => [status, session, className, students, records, now, isEnding, error];
}

/// ViewModel of #9 Live Dashboard (FR8): who punched in, in real time
/// (Firestore streams), and "End session".
class LiveDashboardViewModel extends Cubit<LiveDashboardState> {
  LiveDashboardViewModel(this._sessions, this._attendance, this._classes)
      : super(LiveDashboardState(now: DateTime.now()));

  final SessionRepository _sessions;
  final AttendanceRepository _attendance;
  final ClassRepository _classes;

  StreamSubscription<AttendanceSession?>? _sessionSub;
  StreamSubscription<List<AttendanceRecord>>? _recordsSub;
  StreamSubscription<List<StudentInfo>>? _studentsSub;
  Timer? _ticker;
  String _sessionId = '';

  Future<void> init({required String sessionId, required String teacherId}) async {
    _sessionId = sessionId;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (isClosed) return;
      emit(state.copyWith(now: DateTime.now()));
      _closeWhenTimeIsUp();
    });
    if (sessionId.isEmpty) {
      emit(state.copyWith(status: LiveStatus.notFound));
      return;
    }

    _sessionSub = _sessions.watchSession(sessionId).listen(
      (s) async {
        if (isClosed) return;
        if (s == null) {
          emit(state.copyWith(status: LiveStatus.notFound));
          return;
        }
        final first = state.session == null;
        emit(state.copyWith(status: LiveStatus.ready, session: s));
        if (first) {
          _studentsSub = _classes.watchClassStudents(s.classId).listen(
            (list) {
              if (!isClosed) emit(state.copyWith(students: list));
            },
            onError: (_) {},
          );
          try {
            final info = await _classes.fetchClassInfo(s.classId);
            if (!isClosed && info != null) emit(state.copyWith(className: info.name));
          } on AppFailure {
            // Header falls back to a generic title.
          }
        }
      },
      onError: (_) => _fail(),
    );
    _recordsSub = _attendance.watchSessionRecords(sessionId, teacherId: teacherId).listen(
      (list) {
        if (!isClosed) emit(state.copyWith(records: list));
      },
      onError: (_) => _fail(),
    );
  }

  void _fail() {
    if (isClosed) return;
    emit(state.copyWith(
      status: LiveStatus.error,
      error: () => 'Could not load the live session. Check your connection.',
    ));
  }

  /// Closes the session now (status -> closed). Late students are then rejected
  /// by `firestore.rules`.
  Future<void> endSession() async {
    if (state.isEnding || !state.isOpen) return;
    emit(state.copyWith(isEnding: true, error: () => null));
    try {
      await _sessions.closeSession(_sessionId);
      if (!isClosed) emit(state.copyWith(isEnding: false, session: state.session?.closed()));
    } on AppFailure catch (e) {
      if (!isClosed) emit(state.copyWith(isEnding: false, error: () => e.message));
    }
  }

  bool _autoClosed = false;

  /// The rules already refuse attempts after 2 minutes; this only updates the
  /// stored `status`. If it fails, the next session of the class does it.
  Future<void> _closeWhenTimeIsUp() async {
    final s = state.session;
    if (_autoClosed || s == null || s.status != 'active' || s.isOpenAt(state.now)) return;
    _autoClosed = true;
    try {
      await _sessions.closeSession(_sessionId);
    } on AppFailure {
      // Not important for the teacher.
    }
  }

  @override
  Future<void> close() async {
    _ticker?.cancel();
    await _sessionSub?.cancel();
    await _recordsSub?.cancel();
    await _studentsSub?.cancel();
    return super.close();
  }
}
