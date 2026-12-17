import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_result.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_session.dart';
import 'package:classtrack/features/attendance/domain/entities/geo_position.dart';
import 'package:classtrack/features/attendance/domain/entities/location_failure.dart';
import 'package:classtrack/features/attendance/domain/logic/geo.dart';
import 'package:classtrack/features/attendance/domain/repositories/attendance_repository.dart';
import 'package:classtrack/features/attendance/domain/repositories/location_repository.dart';
import 'package:classtrack/features/attendance/domain/repositories/session_repository.dart';
import 'package:classtrack/features/classes/domain/repositories/class_repository.dart';
import 'package:classtrack/features/quiz/domain/entities/quiz_question.dart';

enum ActiveSessionStatus { loading, ready, notFound, error }

class ActiveSessionState extends Equatable {
  const ActiveSessionState({
    this.status = ActiveSessionStatus.loading,
    this.session,
    this.className,
    required this.now,
    this.position,
    this.isLocating = false,
    this.isSubmitting = false,
    this.isLoadingQuiz = false,
    this.message,
    this.settingsProblem,
    this.result,
    this.quizQuestions,
    this.quizRequest = 0,
  });

  final ActiveSessionStatus status;
  final AttendanceSession? session;
  final String? className;

  /// Ticks every second so the countdown redraws. Remaining time is always
  /// `session.expiryTime - now`; expiryTime comes from the server.
  final DateTime now;

  /// Last GPS fix, used to SHOW the distance to the teacher (FR4).
  final GeoPosition? position;
  final bool isLocating;
  final bool isSubmitting;
  final bool isLoadingQuiz;

  /// Inline problem shown on this screen (GPS off, network error...).
  final String? message;

  /// GPS off or permission blocked: the screen shows an "Open settings" button.
  final LocationProblem? settingsProblem;

  /// Answer from submitAttendance. The screen navigates to Result (#15) on it.
  final AttendanceResult? result;

  final List<QuizQuestion>? quizQuestions;

  /// Increases each time the student taps START QUIZ and questions are ready.
  final int quizRequest;

  bool get isOpen => session != null && session!.isOpenAt(now);
  Duration get remaining => session?.remainingAt(now) ?? Duration.zero;

  /// Once the server accepted the attempt, the button stays disabled:
  /// one record per student per session (FR6).
  bool get alreadyPresent => result?.accepted == true;
  bool get canAct => isOpen && !isSubmitting && !isLoadingQuiz && !alreadyPresent;

  /// Distance from the student to the teacher, or null when unknown.
  double? get distance {
    final s = session;
    final p = position;
    if (s == null || p == null || s.latitude == null || s.longitude == null) return null;
    return Geo.distanceMeters(p.latitude, p.longitude, s.latitude!, s.longitude!);
  }

  /// Hint only. The server repeats the check and has the final word.
  bool? get looksInside {
    final d = distance;
    return d == null ? null : Geo.isWithinRadius(d, session!.radius);
  }

  ActiveSessionState copyWith({
    ActiveSessionStatus? status,
    AttendanceSession? session,
    String? className,
    DateTime? now,
    GeoPosition? position,
    bool? isLocating,
    bool? isSubmitting,
    bool? isLoadingQuiz,
    String? Function()? message,
    LocationProblem? Function()? settingsProblem,
    AttendanceResult? result,
    List<QuizQuestion>? quizQuestions,
    int? quizRequest,
  }) {
    return ActiveSessionState(
      status: status ?? this.status,
      session: session ?? this.session,
      className: className ?? this.className,
      now: now ?? this.now,
      position: position ?? this.position,
      isLocating: isLocating ?? this.isLocating,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      isLoadingQuiz: isLoadingQuiz ?? this.isLoadingQuiz,
      message: message != null ? message() : this.message,
      settingsProblem: settingsProblem != null ? settingsProblem() : this.settingsProblem,
      result: result ?? this.result,
      quizQuestions: quizQuestions ?? this.quizQuestions,
      quizRequest: quizRequest ?? this.quizRequest,
    );
  }

  @override
  List<Object?> get props => [
        status,
        session,
        className,
        now,
        position,
        isLocating,
        isSubmitting,
        isLoadingQuiz,
        message,
        settingsProblem,
        result,
        quizQuestions,
        quizRequest,
      ];
}

/// ViewModel of #13 Active Session (student, FR4 + FR5).
/// Shows the live countdown and the distance to the teacher, then sends the
/// punch-in or the quiz answers to `submitAttendance`. The server decides.
class ActiveSessionViewModel extends Cubit<ActiveSessionState> {
  ActiveSessionViewModel(this._sessions, this._attendance, this._location, this._classes)
      : super(ActiveSessionState(now: DateTime.now()));

  final SessionRepository _sessions;
  final AttendanceRepository _attendance;
  final LocationRepository _location;
  final ClassRepository _classes;

  StreamSubscription<AttendanceSession?>? _sub;
  Timer? _ticker;
  String _sessionId = '';

  Future<void> init(String sessionId) async {
    _sessionId = sessionId;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!isClosed) emit(state.copyWith(now: DateTime.now()));
    });

    if (sessionId.isEmpty) {
      emit(state.copyWith(status: ActiveSessionStatus.notFound));
      return;
    }

    _sub = _sessions.watchSession(sessionId).listen(
      (session) async {
        if (isClosed) return;
        if (session == null) {
          emit(state.copyWith(status: ActiveSessionStatus.notFound));
          return;
        }
        final first = state.session == null;
        emit(state.copyWith(status: ActiveSessionStatus.ready, session: session));
        if (first) {
          await _loadClassName(session.classId);
          await checkLocation();
        }
      },
      onError: (_) {
        if (!isClosed) {
          emit(state.copyWith(
            status: ActiveSessionStatus.error,
            message: () => 'Could not load this session. Check your connection.',
          ));
        }
      },
    );
  }

  Future<void> _loadClassName(String classId) async {
    try {
      final info = await _classes.fetchClassInfo(classId);
      if (!isClosed && info != null) emit(state.copyWith(className: info.name));
    } on AppFailure {
      // The header falls back to a generic title; not worth an error state.
    }
  }

  /// Reads GPS to show "You are 23 m from the teacher". Asks for permission
  /// the first time (location "while in use" only).
  Future<void> checkLocation() async {
    if (state.isLocating || isClosed) return;
    emit(state.copyWith(isLocating: true, message: () => null, settingsProblem: () => null));
    try {
      final p = await _location.currentPosition();
      if (!isClosed) emit(state.copyWith(isLocating: false, position: p));
    } on LocationFailure catch (e) {
      if (!isClosed) {
        emit(state.copyWith(
          isLocating: false,
          message: () => e.message,
          settingsProblem: () => e.needsSettings ? e.problem : null,
        ));
      }
    }
  }

  Future<void> openLocationSettings() async {
    final problem = state.settingsProblem;
    if (problem != null) await _location.openSettings(problem);
  }

  /// Mode 1: single tap.
  Future<void> punchIn() => _submit();

  /// Mode 2: load the questions (no answers inside) and ask the screen to open the quiz.
  Future<void> openQuiz() async {
    if (!state.canAct) return;
    if (state.quizQuestions != null) {
      emit(state.copyWith(quizRequest: state.quizRequest + 1));
      return;
    }
    emit(state.copyWith(isLoadingQuiz: true, message: () => null));
    try {
      final questions = await _sessions.fetchQuizQuestions(_sessionId);
      if (questions.length != AppConstants.quizQuestionCount) {
        emit(state.copyWith(
          isLoadingQuiz: false,
          message: () => 'This quiz is not ready yet. Ask your teacher.',
        ));
        return;
      }
      emit(state.copyWith(
        isLoadingQuiz: false,
        quizQuestions: questions,
        quizRequest: state.quizRequest + 1,
      ));
    } on AppFailure catch (e) {
      emit(state.copyWith(isLoadingQuiz: false, message: () => e.message));
    }
  }

  /// Mode 2: called with the 5 chosen option indexes from the Quiz screen.
  Future<void> submitQuiz(List<int> answers) => _submit(answers: answers);

  Future<void> _submit({List<int>? answers}) async {
    if (state.isSubmitting || state.alreadyPresent) return;
    if (!state.isOpen) {
      emit(state.copyWith(message: () => 'This session has ended.'));
      return;
    }
    emit(state.copyWith(isSubmitting: true, message: () => null, settingsProblem: () => null));
    try {
      // Fresh fix for every attempt (the session rules require it).
      final p = await _location.currentPosition();
      final result = await _attendance.submit(
        sessionId: _sessionId,
        position: p,
        answers: answers,
      );
      emit(state.copyWith(isSubmitting: false, position: p, result: result));
    } on LocationFailure catch (e) {
      emit(state.copyWith(
        isSubmitting: false,
        message: () => e.message,
        settingsProblem: () => e.needsSettings ? e.problem : null,
      ));
    } on AppFailure catch (e) {
      emit(state.copyWith(isSubmitting: false, message: () => e.message));
    }
  }

  @override
  Future<void> close() async {
    _ticker?.cancel();
    await _sub?.cancel();
    return super.close();
  }
}
