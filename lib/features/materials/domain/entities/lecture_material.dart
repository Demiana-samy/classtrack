import 'package:equatable/equatable.dart';

/// One lecture of a class: a file kept in Firestore, or a link (Drive, YouTube...).
class LectureMaterial extends Equatable {
  const LectureMaterial({
    required this.id,
    required this.classId,
    required this.title,
    this.url,
    this.fileName = '',
    this.size = 0,
    this.chunks = 0,
    this.createdAt,
  });

  final String id;
  final String classId;
  final String title;

  /// Null for files.
  final String? url;
  final String fileName;

  /// Bytes.
  final int size;
  final int chunks;
  final DateTime? createdAt;

  bool get isLink => url != null;

  String get sizeLabel => size >= 1024 * 1024
      ? '${(size / (1024 * 1024)).toStringAsFixed(1)} MB'
      : '${(size / 1024).ceil()} KB';

  /// A web address that is safe to open, or null. "drive.google.com/x" gets https.
  static String? normalizeUrl(String input) {
    var t = input.trim();
    if (t.isEmpty || t.contains(RegExp(r'\s'))) return null;
    if (!t.contains('://')) t = 'https://$t';
    final uri = Uri.tryParse(t);
    if (uri == null || !{'http', 'https'}.contains(uri.scheme) || !uri.host.contains('.')) {
      return null;
    }
    return t;
  }

  @override
  List<Object?> get props => [id, classId, title, url, fileName, size, chunks, createdAt];
}

class PickedFile {
  const PickedFile({required this.name, required this.bytes});

  final String name;
  final List<int> bytes;
}
