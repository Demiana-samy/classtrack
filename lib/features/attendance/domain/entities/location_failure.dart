import 'package:classtrack/core/error/failures.dart';

enum LocationProblem { serviceOff, denied, deniedForever, unavailable }

/// GPS could not be read. [problem] tells the UI whether to offer "Open settings".
class LocationFailure extends AppFailure {
  const LocationFailure(super.message, [this.problem = LocationProblem.unavailable]);

  final LocationProblem problem;

  /// GPS off or permission blocked forever: only system settings can fix it.
  bool get needsSettings =>
      problem == LocationProblem.serviceOff || problem == LocationProblem.deniedForever;
}
