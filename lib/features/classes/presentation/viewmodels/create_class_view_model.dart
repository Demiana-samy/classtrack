import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/features/classes/domain/repositories/class_repository.dart';
import 'package:classtrack/features/classes/domain/logic/join_code.dart';

class CreateClassState extends Equatable {
  const CreateClassState({
    required this.joinCode,
    this.isSaving = false,
    this.createdClassId,
    this.error,
  });

  /// Shown before saving (design screen 5) so the teacher can copy it right away.
  final String joinCode;
  final bool isSaving;
  final String? createdClassId;
  final String? error;

  @override
  List<Object?> get props => [joinCode, isSaving, createdClassId, error];
}

/// ViewModel of #5 Create Class. The join code is generated on the phone
/// (6 readable characters) and saved by the teacher (rules check the role).
class CreateClassViewModel extends Cubit<CreateClassState> {
  CreateClassViewModel(this._classes, {String Function() newCode = JoinCode.generate})
      : _newCode = newCode,
        super(CreateClassState(joinCode: newCode()));

  final ClassRepository _classes;
  final String Function() _newCode;

  void newCode() {
    if (state.isSaving || state.createdClassId != null) return;
    emit(CreateClassState(joinCode: _newCode()));
  }

  Future<void> create({
    required String name,
    required String semester,
    required String teacherId,
  }) async {
    if (state.isSaving || state.createdClassId != null) return;
    if (name.trim().isEmpty || semester.trim().isEmpty) {
      emit(CreateClassState(joinCode: state.joinCode, error: 'Enter the class name and semester.'));
      return;
    }
    emit(CreateClassState(joinCode: state.joinCode, isSaving: true));
    try {
      final id = await _classes.createClass(
        name: name,
        semester: semester,
        teacherId: teacherId,
        joinCode: state.joinCode,
      );
      emit(CreateClassState(joinCode: state.joinCode, createdClassId: id));
    } on AppFailure catch (e) {
      emit(CreateClassState(joinCode: state.joinCode, error: e.message));
    }
  }
}
