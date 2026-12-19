import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get_it/get_it.dart';
import 'package:classtrack/features/attendance/data/repositories/excel_results_exporter.dart';
import 'package:classtrack/features/attendance/data/repositories/firebase_attendance_repository.dart';
import 'package:classtrack/features/attendance/data/repositories/firebase_session_repository.dart';
import 'package:classtrack/features/attendance/data/repositories/geolocator_location_repository.dart';
import 'package:classtrack/features/attendance/domain/logic/class_report_loader.dart';
import 'package:classtrack/features/attendance/domain/repositories/attendance_repository.dart';
import 'package:classtrack/features/attendance/domain/repositories/location_repository.dart';
import 'package:classtrack/features/attendance/domain/repositories/results_exporter.dart';
import 'package:classtrack/features/attendance/domain/repositories/session_repository.dart';
import 'package:classtrack/features/attendance/presentation/viewmodels/active_session_view_model.dart';
import 'package:classtrack/features/attendance/presentation/viewmodels/attendance_history_view_model.dart';
import 'package:classtrack/features/attendance/presentation/viewmodels/live_dashboard_view_model.dart';
import 'package:classtrack/features/attendance/presentation/viewmodels/session_results_view_model.dart';
import 'package:classtrack/features/attendance/presentation/viewmodels/start_session_view_model.dart';
import 'package:classtrack/features/auth/data/repositories/firebase_auth_repository.dart';
import 'package:classtrack/features/auth/domain/repositories/auth_repository.dart';
import 'package:classtrack/features/auth/presentation/viewmodels/auth_view_model.dart';
import 'package:classtrack/features/classes/data/repositories/firebase_class_repository.dart';
import 'package:classtrack/features/classes/domain/repositories/class_repository.dart';
import 'package:classtrack/features/classes/presentation/viewmodels/class_details_view_model.dart';
import 'package:classtrack/features/classes/presentation/viewmodels/create_class_view_model.dart';
import 'package:classtrack/features/classes/presentation/viewmodels/join_class_view_model.dart';
import 'package:classtrack/features/classes/presentation/viewmodels/student_classes_view_model.dart';
import 'package:classtrack/features/classes/presentation/viewmodels/teacher_classes_view_model.dart';
import 'package:classtrack/features/materials/data/repositories/firebase_material_repository.dart';
import 'package:classtrack/features/materials/data/repositories/platform_device_files.dart';
import 'package:classtrack/features/materials/domain/repositories/device_files.dart';
import 'package:classtrack/features/materials/domain/repositories/material_repository.dart';
import 'package:classtrack/features/materials/presentation/viewmodels/materials_view_model.dart';

/// Service locator. Screens ask it for a ViewModel; it builds the ViewModel
/// with the repositories it needs (constructor injection, FR9).
final sl = GetIt.instance;

/// Production wiring: Firebase repositories.
void setupDi() {
  final db = FirebaseFirestore.instance;
  final auth = FirebaseAuth.instance;

  registerViewModels(
    auth: FirebaseAuthRepository(auth, db),
    classes: FirebaseClassRepository(db, auth),
    sessions: FirebaseSessionRepository(db, auth),
    attendance: FirebaseAttendanceRepository(db, auth),
    location: GeolocatorLocationRepository(),
    exporter: ExcelResultsExporter(),
    materials: FirebaseMaterialRepository(db),
    files: PlatformDeviceFiles(),
  );
}

/// Registers the repositories behind their interfaces, then every ViewModel.
/// Widget tests call this with fake repositories, so screens run without Firebase.
void registerViewModels({
  required AuthRepository auth,
  required ClassRepository classes,
  required SessionRepository sessions,
  required AttendanceRepository attendance,
  required LocationRepository location,
  required ResultsExporter exporter,
  required MaterialRepository materials,
  required DeviceFiles files,
}) {
  sl
    // Data layer (behind domain interfaces)
    ..registerSingleton<AuthRepository>(auth)
    ..registerSingleton<ClassRepository>(classes)
    ..registerSingleton<SessionRepository>(sessions)
    ..registerSingleton<AttendanceRepository>(attendance)
    ..registerSingleton<LocationRepository>(location)
    ..registerSingleton<ResultsExporter>(exporter)
    ..registerSingleton<MaterialRepository>(materials)
    ..registerSingleton<DeviceFiles>(files)
    ..registerLazySingleton(() => ClassReportLoader(sl(), sl(), sl(), sl()))
    // Presentation layer: one ViewModel per screen
    ..registerLazySingleton(() => AuthViewModel(sl()))
    ..registerFactory(() => TeacherClassesViewModel(sl()))
    ..registerFactory(() => CreateClassViewModel(sl()))
    ..registerFactory(() => ClassDetailsViewModel(sl(), sl(), sl()))
    ..registerFactory(() => MaterialsViewModel(sl(), sl()))
    ..registerFactory(() => StartSessionViewModel(sl(), sl()))
    ..registerFactory(() => LiveDashboardViewModel(sl(), sl(), sl()))
    ..registerFactory(() => SessionResultsViewModel(sl(), sl(), sl(), sl()))
    ..registerFactory(() => StudentClassesViewModel(sl(), sl()))
    ..registerFactory(() => JoinClassViewModel(sl()))
    ..registerFactory(() => ActiveSessionViewModel(sl(), sl(), sl(), sl()))
    ..registerFactory(() => AttendanceHistoryViewModel(sl(), sl(), sl()));
}
