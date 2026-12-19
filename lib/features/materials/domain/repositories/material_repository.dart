import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/features/materials/domain/entities/lecture_material.dart';

/// Lectures of a class. Futures throw [AppFailure].
abstract interface class MaterialRepository {
  /// Newest first, live.
  Stream<List<LectureMaterial>> watch(String classId);

  /// [onProgress] gets 0..1.
  Future<void> addFile({
    required String classId,
    required String title,
    required PickedFile file,
    void Function(double)? onProgress,
  });

  Future<void> addLink({required String classId, required String title, required String url});

  Future<PickedFile> download(LectureMaterial material);

  Future<void> delete(LectureMaterial material);
}
