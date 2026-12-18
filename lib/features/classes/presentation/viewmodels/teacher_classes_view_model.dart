import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:classtrack/features/classes/domain/entities/class_info.dart';
import 'package:classtrack/features/classes/domain/repositories/class_repository.dart';
import 'package:classtrack/core/error/failures.dart';

enum TeacherClassesStatus { loading, ready, error }

class TeacherClassesState extends Equatable {
  const TeacherClassesState({
    this.status = TeacherClassesStatus.loading,
    this.classes = const [],
    this.studentCounts = const {},
    this.error,
  });

  final TeacherClassesStatus status;
  final List<ClassInfo> classes;

  /// classId -> enrolled students. Missing while still loading.
  final Map<String, int> studentCounts;
  final String? error;

  @override
  List<Object?> get props => [status, classes, studentCounts, error];
}

/// ViewModel of #4 Teacher Home: my classes, live, with student counts.
class TeacherClassesViewModel extends Cubit<TeacherClassesState> {
  TeacherClassesViewModel(this._classes) : super(const TeacherClassesState());

  final ClassRepository _classes;
  StreamSubscription<List<ClassInfo>>? _sub;
  String _teacherId = '';

  Future<void> init(String teacherId) async {
    _teacherId = teacherId;
    _listen();
  }

  void retry() {
    _sub?.cancel();
    emit(const TeacherClassesState());
    _listen();
  }

  void _listen() {
    _sub = _classes.watchTeacherClasses(_teacherId).listen(
      (classes) async {
        if (isClosed) return;
        emit(TeacherClassesState(
          status: TeacherClassesStatus.ready,
          classes: classes,
          studentCounts: state.studentCounts,
        ));
        await _loadCounts(classes);
      },
      onError: (_) {
        if (!isClosed) {
          emit(const TeacherClassesState(
            status: TeacherClassesStatus.error,
            error: 'Could not load your classes. Check your connection.',
          ));
        }
      },
    );
  }

  Future<void> _loadCounts(List<ClassInfo> classes) async {
    try {
      final counts = await Future.wait(classes.map((c) => _classes.fetchStudentCount(c.id)));
      if (isClosed) return;
      emit(TeacherClassesState(
        status: state.status,
        classes: state.classes,
        studentCounts: {for (var i = 0; i < classes.length; i++) classes[i].id: counts[i]},
      ));
    } on AppFailure {
      // Counts are extra info; the list still works without them.
    }
  }

  /// Teacher Home calls this when coming back from Create Class / Class Details.
  Future<void> refreshCounts() => _loadCounts(state.classes);

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
