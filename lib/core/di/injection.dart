import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get_it/get_it.dart';
import 'package:classtrack/features/attendance/data/repositories/firebase_attendance_repository.dart';
import 'package:classtrack/features/attendance/data/repositories/geolocator_location_repository.dart';
import 'package:classtrack/features/attendance/data/repositories/firebase_session_repository.dart';
import 'package:classtrack/features/attendance/presentation/viewmodels/active_session_view_model.dart';
import 'package:classtrack/features/attendance/presentation/viewmodels/attendance_history_view_model.dart';
import 'package:classtrack/features/attendance/presentation/viewmodels/live_dashboard_view_model.dart';
import 'package:classtrack/features/attendance/presentation/viewmodels/session_results_view_model.dart';
import 'package:classtrack/features/attendance/presentation/viewmodels/start_session_view_model.dart';
import 'package:classtrack/features/auth/data/repositories/firebase_auth_repository.dart';
import 'package:classtrack/features/auth/presentation/viewmodels/auth_view_model.dart';
import 'package:classtrack/features/classes/data/repositories/firebase_class_repository.dart';
import 'package:classtrack/features/classes/presentation/viewmodels/class_details_view_model.dart';
import 'package:classtrack/features/classes/presentation/viewmodels/create_class_view_model.dart';
import 'package:classtrack/features/classes/presentation/viewmodels/join_class_view_model.dart';
import 'package:classtrack/features/classes/presentation/viewmodels/student_classes_view_model.dart';
import 'package:classtrack/features/classes/presentation/viewmodels/teacher_classes_view_model.dart';

final sl = GetIt.instance;

void setupDi() {
  final db = FirebaseFirestore.instance;
  final functions = FirebaseFunctions.instance;

  sl
    ..registerLazySingleton(() => AuthRepository(FirebaseAuth.instance, db))
    ..registerLazySingleton(() => ClassRepository(db, functions))
    ..registerLazySingleton(() => SessionRepository(db, functions))
    ..registerLazySingleton(() => AttendanceRepository(db, functions))
    ..registerLazySingleton(() => LocationService())
    ..registerLazySingleton(() => AuthViewModel(sl<AuthRepository>()))
    ..registerFactory(() => StartSessionViewModel(sl<SessionRepository>(), sl<LocationService>()))
    ..registerFactory(
      () => ActiveSessionViewModel(
        sl<SessionRepository>(),
        sl<AttendanceRepository>(),
        sl<LocationService>(),
        sl<ClassRepository>(),
      ),
    )
    ..registerFactory(() => StudentClassesViewModel(sl<ClassRepository>(), sl<SessionRepository>()))
    ..registerFactory(() => JoinClassViewModel(sl<ClassRepository>()))
    ..registerFactory(
      () => AttendanceHistoryViewModel(
        sl<AttendanceRepository>(),
        sl<SessionRepository>(),
        sl<ClassRepository>(),
      ),
    )
    // Teacher side
    ..registerFactory(() => TeacherClassesViewModel(sl<ClassRepository>()))
    ..registerFactory(() => CreateClassViewModel(sl<ClassRepository>()))
    ..registerFactory(() => ClassDetailsViewModel(sl<ClassRepository>(), sl<SessionRepository>()))
    ..registerFactory(
      () => LiveDashboardViewModel(
        sl<SessionRepository>(),
        sl<AttendanceRepository>(),
        sl<ClassRepository>(),
      ),
    )
    ..registerFactory(
      () => SessionResultsViewModel(
        sl<SessionRepository>(),
        sl<AttendanceRepository>(),
        sl<ClassRepository>(),
      ),
    );
}
