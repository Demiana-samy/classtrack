import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/features/materials/domain/entities/lecture_material.dart';

/// Files and links on the user's device. Throws [AppFailure].
abstract interface class DeviceFiles {
  /// Null when the user cancelled.
  Future<PickedFile?> pick();

  /// False when the user cancelled.
  Future<bool> save(PickedFile file);

  Future<void> openLink(String url);
}
