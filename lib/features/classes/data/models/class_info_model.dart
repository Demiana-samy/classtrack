import 'package:classtrack/features/classes/domain/entities/class_info.dart';

/// `classes/{id}` document -> [ClassInfo].
class ClassInfoModel {
  const ClassInfoModel._();

  static ClassInfo fromMap(String id, Map<String, dynamic> m) => ClassInfo(
        id: id,
        name: m['name'] as String? ?? '',
        semester: m['semester'] as String? ?? '',
        teacherId: m['teacherID'] as String? ?? '',
        joinCode: m['joinCode'] as String? ?? '',
      );
}
