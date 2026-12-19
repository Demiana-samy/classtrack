import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/features/materials/domain/entities/lecture_material.dart';
import 'package:classtrack/features/materials/domain/repositories/device_files.dart';
import 'package:classtrack/features/materials/domain/repositories/material_repository.dart';

class MaterialsState extends Equatable {
  const MaterialsState({
    this.loading = true,
    this.items = const [],
    this.error,
    this.upload,
    this.busyId,
  });

  final bool loading;
  final List<LectureMaterial> items;
  final String? error;

  /// 0..1 while a file is uploading.
  final double? upload;

  /// The lecture that is downloading or being deleted.
  final String? busyId;

  bool get busy => upload != null || busyId != null;

  @override
  List<Object?> get props => [loading, items, error, upload, busyId];
}

/// Lectures of one class, for the teacher and the student.
/// Actions return the message to show, or null when there is nothing to say.
class MaterialsViewModel extends Cubit<MaterialsState> {
  MaterialsViewModel(this._repo, this._files) : super(const MaterialsState());

  final MaterialRepository _repo;
  final DeviceFiles _files;
  StreamSubscription<List<LectureMaterial>>? _sub;
  String _classId = '';

  void init(String classId) {
    _classId = classId;
    _sub?.cancel();
    emit(const MaterialsState());
    _sub = _repo.watch(classId).listen(
      (items) => _emit(items: items),
      onError: (_) {
        if (!isClosed) {
          emit(const MaterialsState(loading: false, error: 'Could not load the lectures.'));
        }
      },
    );
  }

  void retry() => init(_classId);

  void _emit({List<LectureMaterial>? items, double? upload, String? busyId, bool keep = true}) {
    if (isClosed) return;
    emit(MaterialsState(
      loading: items == null && state.loading,
      items: items ?? state.items,
      upload: upload ?? (keep ? state.upload : null),
      busyId: busyId ?? (keep ? state.busyId : null),
    ));
  }

  Future<String?> _run(Future<String?> Function() action) async {
    try {
      return await action();
    } on AppFailure catch (e) {
      return e.message;
    } finally {
      _emit(keep: false);
    }
  }

  Future<String?> uploadFile() => _run(() async {
        final file = await _files.pick();
        if (file == null) return null;
        _emit(upload: 0);
        final dot = file.name.lastIndexOf('.');
        await _repo.addFile(
          classId: _classId,
          title: dot > 0 ? file.name.substring(0, dot) : file.name,
          file: file,
          onProgress: (p) => _emit(upload: p),
        );
        return 'Lecture uploaded. Your students can see it now.';
      });

  Future<String?> addLink(String title, String url) => _run(() async {
        final clean = LectureMaterial.normalizeUrl(url);
        if (clean == null) return 'Enter a full link, like https://drive.google.com/...';
        await _repo.addLink(
          classId: _classId,
          title: title.trim().isEmpty ? Uri.parse(clean).host : title.trim(),
          url: clean,
        );
        return 'Link added. Your students can see it now.';
      });

  Future<String?> open(LectureMaterial m) => _run(() async {
        if (m.isLink) {
          await _files.openLink(m.url!);
          return null;
        }
        _emit(busyId: m.id);
        return await _files.save(await _repo.download(m)) ? '${m.fileName} downloaded.' : null;
      });

  Future<String?> delete(LectureMaterial m) => _run(() async {
        _emit(busyId: m.id);
        await _repo.delete(m);
        return 'Lecture deleted.';
      });

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
