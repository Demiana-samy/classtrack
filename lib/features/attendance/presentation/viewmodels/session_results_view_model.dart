import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:classtrack/features/classes/domain/repositories/class_repository.dart';
import 'package:classtrack/features/attendance/domain/repositories/attendance_repository.dart';
import 'package:classtrack/features/attendance/domain/repositories/session_repository.dart';
import 'package:classtrack/features/attendance/domain/logic/class_report_loader.dart';
import 'package:classtrack/features/attendance/domain/logic/session_results.dart';

enum ResultsStatus { loading, ready, notFound, error }

class SessionResultsState extends Equatable {
  const SessionResultsState({
    this.status = ResultsStatus.loading,
    this.results,
    this.className = '',
    this.error,
  });

  final ResultsStatus status;
  final SessionResults? results;
  final String className;
  final String? error;

  @override
  List<Object?> get props => [status, results?.rows, results?.session, className, error];
}

/// ViewModel of #10 Session Results (FR8): present, rejected and absent
/// students, ordered by score.
class SessionResultsViewModel extends Cubit<SessionResultsState> {
  SessionResultsViewModel(this._sessions, this._attendance, this._classes, this._report)
      : super(const SessionResultsState());

  final SessionRepository _sessions;
  final AttendanceRepository _attendance;
  final ClassRepository _classes;
  final ClassReportLoader _report;

  /// Excel of the whole class: this session and all the others.
  Future<String?> exportExcel(String teacherId) => _report.exportExcel(
        classId: state.results!.session.classId,
        teacherId: teacherId,
        className: state.className,
      );

  Future<void> load({required String sessionId, required String teacherId}) async {
    emit(const SessionResultsState());
    try {
      final session = await _sessions.fetchSession(sessionId);
      if (session == null) {
        if (!isClosed) emit(const SessionResultsState(status: ResultsStatus.notFound));
        return;
      }
      final (students, records, info) = await (
        _classes.fetchClassStudents(session.classId),
        _attendance.fetchSessionRecords(sessionId, teacherId: teacherId),
        _classes.fetchClassInfo(session.classId),
      ).wait;
      if (isClosed) return;
      emit(SessionResultsState(
        status: ResultsStatus.ready,
        className: info?.name ?? '',
        results: SessionResults.build(session: session, students: students, records: records),
      ));
    } catch (_) {
      if (!isClosed) {
        emit(const SessionResultsState(
          status: ResultsStatus.error,
          error: 'Could not load the results. Check your connection.',
        ));
      }
    }
  }
}
