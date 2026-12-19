import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/features/classes/domain/entities/class_info.dart';
import 'package:classtrack/features/classes/domain/repositories/class_repository.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_record.dart';
import 'package:classtrack/features/attendance/domain/repositories/attendance_repository.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_session.dart';
import 'package:classtrack/features/attendance/domain/logic/student_progress.dart';
import 'package:classtrack/features/attendance/domain/repositories/session_repository.dart';
import 'package:classtrack/core/error/failures.dart';

/// One row of #16 Attendance History.
class HistoryEntry extends Equatable {
  const HistoryEntry({
    required this.sessionId,
    required this.classId,
    required this.className,
    required this.date,
    required this.mode,
    required this.status,
    this.distance,
    this.quizScore,
  });

  final String sessionId;
  final String classId;
  final String className;
  final DateTime date;
  final String mode;
  final String status; // present | rejected | absent
  final double? distance;
  final int? quizScore;

  @override
  List<Object?> get props =>
      [sessionId, classId, className, date, mode, status, distance, quizScore];
}

enum HistoryStatus { loading, ready, error }

class AttendanceHistoryState extends Equatable {
  const AttendanceHistoryState({
    this.status = HistoryStatus.loading,
    this.entries = const [],
    this.error,
  });

  final HistoryStatus status;
  final List<HistoryEntry> entries;
  final String? error;

  List<HistoryEntry> ofClass(String classId) => entries.where((e) => e.classId == classId).toList();

  StudentProgress progressIn(String classId) => StudentProgress.of([
        for (final e in ofClass(classId).reversed) // oldest first
          SessionMark(status: e.status, quizScore: e.quizScore),
      ]);

  @override
  List<Object?> get props => [status, entries, error];
}

/// ViewModel of #16 Attendance History. Builds the history from my records
/// plus finished sessions I have no record for (those count as **absent**,
/// like "Ali — Not submitted — Absent").
class AttendanceHistoryViewModel extends Cubit<AttendanceHistoryState> {
  AttendanceHistoryViewModel(this._attendance, this._sessions, this._classes)
      : super(const AttendanceHistoryState());

  final AttendanceRepository _attendance;
  final SessionRepository _sessions;
  final ClassRepository _classes;

  Future<void> load(String studentId) async {
    if (state.status != HistoryStatus.loading) {
      emit(AttendanceHistoryState(entries: state.entries));
    }
    try {
      final records = await _attendance.fetchStudentRecords(studentId);
      final joined = await _classes.fetchStudentJoinDates(studentId);
      final enrolled = joined.keys.toList();
      final classIds = {
        ...enrolled,
        ...records.map((r) => r.classId).where((id) => id.isNotEmpty),
      }.toList();

      // A class I left is no longer readable (rules): its name falls back to "Class".
      final infos = await Future.wait(
        classIds.map((id) => _classes.fetchClassInfo(id).catchError((_) => null)),
      );
      final names = {
        for (final info in infos.whereType<ClassInfo>()) info.id: info.name,
      };
      // Absent rows only for classes I am still enrolled in.
      final sessionLists = await Future.wait(
        enrolled.map(
          (id) => _sessions.fetchSessionHistory(id).catchError((_) => <AttendanceSession>[]),
        ),
      );

      final entries = buildEntries(
        records: records,
        sessions: sessionLists.expand((l) => l).toList(),
        classNames: names,
        joinedAt: joined,
        now: DateTime.now(),
      );
      if (!isClosed) emit(AttendanceHistoryState(status: HistoryStatus.ready, entries: entries));
    } on AppFailure {
      if (!isClosed) {
        emit(const AttendanceHistoryState(
          status: HistoryStatus.error,
          error: 'Could not load your attendance. Check your connection.',
        ));
      }
    }
  }

  /// Pure merge step, kept static so it can be unit tested without Firebase.
  static List<HistoryEntry> buildEntries({
    required List<AttendanceRecord> records,
    required List<AttendanceSession> sessions,
    required Map<String, String> classNames,
    Map<String, DateTime?> joinedAt = const {},
    required DateTime now,
  }) {
    final bySession = {for (final r in records) r.sessionId: r};
    final sessionById = {for (final s in sessions) s.id: s};
    final entries = <HistoryEntry>[];

    for (final s in sessions) {
      final r = bySession[s.id];
      if (r == null && s.isOpenAt(now)) continue; // still running: not absent yet
      final since = joinedAt[s.classId];
      if (r == null && since != null && s.startTime.isBefore(since)) continue; // before I joined
      entries.add(HistoryEntry(
        sessionId: s.id,
        classId: s.classId,
        className: classNames[s.classId] ?? 'Class',
        date: s.startTime,
        mode: s.mode,
        status: r?.status ?? 'absent',
        distance: r?.distance,
        quizScore: r?.quizScore,
      ));
    }
    // Records whose session is not in the list (e.g. older than the fetch limit).
    for (final r in records) {
      if (sessionById.containsKey(r.sessionId)) continue;
      entries.add(HistoryEntry(
        sessionId: r.sessionId,
        classId: r.classId,
        className: classNames[r.classId] ?? 'Class',
        date: r.timestamp ?? DateTime.fromMillisecondsSinceEpoch(0),
        mode: r.quizScore != null || r.quizSubmitted ? Modes.quiz : Modes.punchIn,
        status: r.status,
        distance: r.distance,
        quizScore: r.quizScore,
      ));
    }
    entries.sort((a, b) => b.date.compareTo(a.date));
    return entries;
  }
}
