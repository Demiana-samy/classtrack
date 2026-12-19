import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/core/error/guard.dart';
import 'package:classtrack/features/classes/data/models/class_info_model.dart';
import 'package:classtrack/features/classes/domain/entities/class_info.dart';
import 'package:classtrack/features/classes/domain/entities/join_result.dart';
import 'package:classtrack/features/classes/domain/entities/student_info.dart';
import 'package:classtrack/features/classes/domain/logic/join_code.dart';
import 'package:classtrack/features/classes/domain/repositories/class_repository.dart';

class FirebaseClassRepository implements ClassRepository {
  FirebaseClassRepository(this._db, this._auth);

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  /// The class and `joinCodes/{code}` are one write; rules refuse a code that is taken.
  @override
  Future<String> createClass({
    required String name,
    required String semester,
    required String teacherId,
    required String joinCode,
  }) =>
      guardFirebase(() async {
        final ref = _db.collection(Col.classes).doc();
        final codeRef = _db.collection(Col.joinCodes).doc(joinCode);
        if ((await codeRef.get()).exists) {
          throw const AppFailure('This code is already used. Generate a new one.');
        }
        await _db.runTransaction((tx) async {
          tx.set(ref, {
            'name': name.trim(),
            'semester': semester.trim(),
            'teacherID': teacherId,
            'joinCode': joinCode,
            'createdAt': FieldValue.serverTimestamp(),
          });
          tx.set(codeRef, {'classID': ref.id, 'teacherID': teacherId});
        });
        return ref.id;
      }, fallback: 'Could not create the class. Check your connection.');

  @override
  Stream<List<ClassInfo>> watchTeacherClasses(String teacherId) =>
      _db.collection(Col.classes).where('teacherID', isEqualTo: teacherId).snapshots().map(
            (q) => q.docs.map((d) => ClassInfoModel.fromMap(d.id, d.data())).toList()
              ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
          );

  /// Aggregate count: no enrollment documents are downloaded.
  @override
  Future<int> fetchStudentCount(String classId) => guardFirebase(() async {
        final agg = await _db
            .collection(Col.enrollments)
            .where('classID', isEqualTo: classId)
            .count()
            .get();
        return agg.count ?? 0;
      });

  @override
  Stream<List<StudentInfo>> watchClassStudents(String classId) =>
      _enrollmentsOf(classId).snapshots().asyncMap(_studentsFromEnrollments);

  @override
  Future<List<StudentInfo>> fetchClassStudents(String classId) => guardFirebase(
        () async => _studentsFromEnrollments(await _enrollmentsOf(classId).get()),
      );

  Query<Map<String, dynamic>> _enrollmentsOf(String classId) =>
      _db.collection(Col.enrollments).where('classID', isEqualTo: classId);

  /// Enrollments joined with `users` (name, studentID), sorted by name.
  Future<List<StudentInfo>> _studentsFromEnrollments(QuerySnapshot<Map<String, dynamic>> q) async {
    final joined = <String, DateTime?>{
      for (final d in q.docs)
        if ((d.data()['studentID'] as String? ?? '').isNotEmpty)
          d.data()['studentID'] as String: (d.data()['joinedAt'] as Timestamp?)?.toDate(),
    };
    final users = await _fetchUsers(joined.keys.toList());
    return joined.entries
        .map((e) => (users[e.key] ?? StudentInfo(id: e.key, name: 'Student')).withJoinedAt(e.value))
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  /// `users` docs by uid, 30 per query (Firestore `whereIn` limit).
  Future<Map<String, StudentInfo>> _fetchUsers(List<String> uids) async {
    final result = <String, StudentInfo>{};
    for (var i = 0; i < uids.length; i += 30) {
      final chunk = uids.sublist(i, i + 30 > uids.length ? uids.length : i + 30);
      final q = await _db.collection(Col.users).where(FieldPath.documentId, whereIn: chunk).get();
      for (final d in q.docs) {
        result[d.id] = StudentInfo(
          id: d.id,
          name: d.data()['name'] as String? ?? 'Student',
          studentNumber: d.data()['studentID'] as String? ?? '',
        );
      }
    }
    return result;
  }

  /// Null if missing or not readable (rules: only the teacher and enrolled students).
  @override
  Future<ClassInfo?> fetchClassInfo(String classId) => guardFirebase(() async {
        if (classId.isEmpty) return null;
        final doc = await _db.collection(Col.classes).doc(classId).get();
        final data = doc.data();
        return data == null ? null : ClassInfoModel.fromMap(doc.id, data);
      });

  /// The code is sent with the enrollment and `firestore.rules` compare it with
  /// the code of the class, so nobody can enroll without it.
  @override
  Future<JoinResult> joinByCode(String code) => guardFirebase(() async {
        const invalid = AppFailure('That class code is not valid.');
        final clean = JoinCode.normalize(code);
        if (clean.length != JoinCode.length) throw invalid;
        final found = await _db.collection(Col.joinCodes).doc(clean).get();
        if (!found.exists) throw invalid;

        final classId = found.data()!['classID'] as String;
        final uid = _auth.currentUser!.uid;
        final ref = _db.collection(Col.enrollments).doc('${classId}_$uid');
        final alreadyJoined = (await ref.get()).exists;
        if (!alreadyJoined) {
          try {
            await _db.runTransaction((tx) async {
              tx.set(ref, {
                'classID': classId,
                'studentID': uid,
                'joinedAt': FieldValue.serverTimestamp(),
              });
              tx.set(ref.collection('private').doc('join'), {'classID': classId, 'code': clean});
            });
          } on FirebaseException catch (e) {
            if (e.code == 'permission-denied') {
              throw const AppFailure('Only students can join a class.');
            }
            rethrow;
          }
        }
        final info = await fetchClassInfo(classId);
        return JoinResult(
          classId: classId,
          className: info?.name ?? '',
          alreadyJoined: alreadyJoined,
        );
      });

  @override
  Stream<List<String>> watchStudentClassIds(String studentId) =>
      _enrollmentsOfStudent(studentId).snapshots().map((q) => q.docs
          .map((d) => d.data()['classID'] as String? ?? '')
          .where((id) => id.isNotEmpty)
          .toList());

  @override
  Future<Map<String, DateTime?>> fetchStudentJoinDates(String studentId) => guardFirebase(() async {
        final q = await _enrollmentsOfStudent(studentId).get();
        return {
          for (final d in q.docs)
            if ((d.data()['classID'] as String? ?? '').isNotEmpty)
              d.data()['classID'] as String: (d.data()['joinedAt'] as Timestamp?)?.toDate(),
        };
      });

  Query<Map<String, dynamic>> _enrollmentsOfStudent(String studentId) =>
      _db.collection(Col.enrollments).where('studentID', isEqualTo: studentId);
}
