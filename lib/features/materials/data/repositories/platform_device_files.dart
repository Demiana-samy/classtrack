import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/features/materials/domain/entities/lecture_material.dart';
import 'package:classtrack/features/materials/domain/repositories/device_files.dart';

class PlatformDeviceFiles implements DeviceFiles {
  static const tooLarge = AppFailure(
    'This file is larger than ${AppConstants.maxFileMegabytes} MB. '
    'Put it on Google Drive and use "Add link".',
  );

  @override
  Future<PickedFile?> pick() async {
    try {
      final f = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const [
          'pdf', 'ppt', 'pptx', 'doc', 'docx', 'xls', 'xlsx', 'txt', 'zip', 'png', 'jpg', 'jpeg', //
        ],
      );
      if (f == null) return null;
      const max = AppConstants.maxFileMegabytes * 1024 * 1024;
      if ((f.lengthSync() ?? 0) > max) throw tooLarge;
      final bytes = await f.readAsBytes();
      if (bytes.length > max) throw tooLarge;
      if (bytes.isEmpty) throw const AppFailure('This file is empty.');
      return PickedFile(name: f.name, bytes: bytes);
    } on AppFailure {
      rethrow;
    } catch (e) {
      if (kDebugMode) debugPrint('Pick failed: $e');
      throw const AppFailure('Could not read this file.');
    }
  }

  @override
  Future<bool> save(PickedFile file) async {
    try {
      final uri = await FilePicker.saveFile(
        fileName: file.name,
        bytes: Uint8List.fromList(file.bytes),
        mimeType: _mime(file.name),
      );
      return kIsWeb || uri != null;
    } catch (e) {
      if (kDebugMode) debugPrint('Save failed: $e');
      throw const AppFailure('Could not save the file. Try again.');
    }
  }

  @override
  Future<void> openLink(String url) async {
    var ok = false;
    try {
      ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok) throw const AppFailure('Could not open this link.');
  }

  static String _mime(String name) => switch (name.split('.').last.toLowerCase()) {
        'pdf' => 'application/pdf',
        'png' => 'image/png',
        'jpg' || 'jpeg' => 'image/jpeg',
        'txt' => 'text/plain',
        'zip' => 'application/zip',
        'doc' => 'application/msword',
        'docx' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'ppt' => 'application/vnd.ms-powerpoint',
        'pptx' => 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
        'xls' => 'application/vnd.ms-excel',
        'xlsx' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        _ => 'application/octet-stream',
      };
}
