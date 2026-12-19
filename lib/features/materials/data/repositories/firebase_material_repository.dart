import 'dart:math';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/core/error/guard.dart';
import 'package:classtrack/features/materials/domain/entities/lecture_material.dart';
import 'package:classtrack/features/materials/domain/repositories/material_repository.dart';

/// Cloud Storage needs a paid plan, so a file is kept in Firestore, cut into
/// parts because one document holds at most 1 MiB:
/// `classes/{classId}/materials/{id}/chunks/{0..}`.
class FirebaseMaterialRepository implements MaterialRepository {
  FirebaseMaterialRepository(this._db);

  static const chunkBytes = 900000;
  static const _timeout = Duration(seconds: 60);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _materials(String classId) =>
      _db.collection(Col.classes).doc(classId).collection(Col.materials);

  @override
  Stream<List<LectureMaterial>> watch(String classId) =>
      _materials(classId).orderBy('createdAt', descending: true).snapshots().map(
            (q) => [
              for (final d in q.docs)
                LectureMaterial(
                  id: d.id,
                  classId: classId,
                  title: d.data()['title'] as String? ?? 'Lecture',
                  url: d.data()['url'] as String?,
                  fileName: d.data()['fileName'] as String? ?? '',
                  size: (d.data()['size'] as num?)?.toInt() ?? 0,
                  chunks: (d.data()['chunks'] as num?)?.toInt() ?? 0,
                  createdAt: (d.data()['createdAt'] as Timestamp?)?.toDate(),
                ),
            ],
          );

  @override
  Future<void> addFile({
    required String classId,
    required String title,
    required PickedFile file,
    void Function(double)? onProgress,
  }) =>
      guardFirebase(() async {
        final bytes = Uint8List.fromList(file.bytes);
        final ref = _materials(classId).doc();
        final count = (bytes.length / chunkBytes).ceil();
        try {
          for (var i = 0; i < count; i++) {
            final part = Uint8List.fromList(
              bytes.sublist(i * chunkBytes, min((i + 1) * chunkBytes, bytes.length)),
            );
            await ref.collection('chunks').doc('$i').set({'data': Blob(part)}).timeout(_timeout);
            onProgress?.call((i + 1) / count);
          }
          // Last, so students never see a file that is not complete.
          await ref.set({
            'title': title,
            'fileName': file.name,
            'size': bytes.length,
            'chunks': count,
            'createdAt': FieldValue.serverTimestamp(),
          }).timeout(_timeout);
        } catch (_) {
          _deleteChunks(ref, count).ignore();
          rethrow;
        }
      }, fallback: 'Could not upload the file. Check your connection.');

  @override
  Future<void> addLink({required String classId, required String title, required String url}) =>
      guardFirebase(
        () => _materials(classId).doc().set({
          'title': title,
          'url': url,
          'createdAt': FieldValue.serverTimestamp(),
        }).timeout(_timeout),
        fallback: 'Could not add the link. Check your connection.',
      );

  @override
  Future<PickedFile> download(LectureMaterial m) => guardFirebase(() async {
        final chunks = _materials(m.classId).doc(m.id).collection('chunks');
        final parts = await Future.wait(
          [for (var i = 0; i < m.chunks; i++) chunks.doc('$i').get()],
        ).timeout(_timeout);
        final bytes = BytesBuilder(copy: false);
        for (final p in parts) {
          bytes.add((p.data()!['data'] as Blob).bytes);
        }
        if (bytes.length != m.size) throw const AppFailure('This file is not complete.');
        return PickedFile(name: m.fileName, bytes: bytes.takeBytes());
      }, fallback: 'Could not download the file. Check your connection.');

  @override
  Future<void> delete(LectureMaterial m) => guardFirebase(() async {
        final ref = _materials(m.classId).doc(m.id);
        await _deleteChunks(ref, m.chunks).timeout(_timeout);
        await ref.delete().timeout(_timeout);
      }, fallback: 'Could not delete it. Check your connection.');

  Future<void> _deleteChunks(DocumentReference<Map<String, dynamic>> ref, int count) =>
      Future.wait([for (var i = 0; i < count; i++) ref.collection('chunks').doc('$i').delete()]);
}
