import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/features/classes/domain/repositories/class_repository.dart';
import 'package:classtrack/features/classes/domain/logic/join_code.dart';

enum JoinStatus { editing, joining, joined, failed }

class JoinClassState extends Equatable {
  const JoinClassState({
    this.code = '',
    this.status = JoinStatus.editing,
    this.className,
    this.alreadyJoined = false,
    this.error,
    this.scanTime,
  });

  static const codeLength = JoinCode.length;

  final String code;
  final JoinStatus status;
  final String? className;
  final bool alreadyJoined;
  final String? error;

  /// How long the on-device QR scan took (shown in the UI, used for the latency report).
  final Duration? scanTime;

  bool get isComplete => code.length == codeLength;
  bool get canJoin => isComplete && status != JoinStatus.joining && status != JoinStatus.joined;

  @override
  List<Object?> get props => [code, status, className, alreadyJoined, error, scanTime];
}

/// ViewModel of #12 Join Class. The student types the code or scans the
/// teacher's QR code (on-device ML Kit). The server checks the code.
class JoinClassViewModel extends Cubit<JoinClassState> {
  JoinClassViewModel(this._classes) : super(const JoinClassState());

  final ClassRepository _classes;

  void setCode(String raw) {
    if (state.status == JoinStatus.joining || state.status == JoinStatus.joined) return;
    emit(JoinClassState(code: JoinCode.normalize(raw)));
  }

  /// Called by the QR scanner with the raw barcode value.
  /// Returns false (and shows an error) when the QR is not a ClassTrack code.
  Future<bool> joinFromQr(String? rawValue, {Duration? scanTime}) async {
    if (state.status == JoinStatus.joining || state.status == JoinStatus.joined) return false;
    final code = JoinCode.fromQrPayload(rawValue);
    if (code == null) {
      emit(JoinClassState(
        code: state.code,
        status: JoinStatus.failed,
        error: 'This QR code is not a ClassTrack class code.',
      ));
      return false;
    }
    emit(JoinClassState(code: code, scanTime: scanTime));
    await join();
    return true;
  }

  Future<void> join() async {
    if (!state.canJoin) return;
    final code = state.code;
    final scan = state.scanTime;
    emit(JoinClassState(code: code, status: JoinStatus.joining, scanTime: scan));
    try {
      final r = await _classes.joinByCode(code);
      emit(JoinClassState(
        code: code,
        status: JoinStatus.joined,
        className: r.className,
        alreadyJoined: r.alreadyJoined,
        scanTime: scan,
      ));
    } on AppFailure catch (e) {
      emit(JoinClassState(code: code, status: JoinStatus.failed, error: e.message, scanTime: scan));
    }
  }
}
