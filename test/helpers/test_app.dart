import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:classtrack/core/di/injection.dart';
import 'package:classtrack/core/router/app_routes.dart';
import 'package:classtrack/core/theme/app_theme.dart';
import 'package:classtrack/features/auth/domain/entities/app_user.dart';
import 'package:classtrack/features/auth/presentation/viewmodels/auth_view_model.dart';

import '../fakes/fake_repositories.dart';

/// All fakes used by one widget test.
class Fakes {
  final auth = FakeAuthRepository();
  final classes = FakeClassRepository();
  final sessions = FakeSessionRepository();
  final attendance = FakeAttendanceRepository();
  final location = FakeLocationRepository();
  final exporter = FakeResultsExporter();
  final materials = FakeMaterialRepository();
  final files = FakeDeviceFiles();

  /// Same wiring as the real app (`registerViewModels`), but with fakes.
  Future<void> register() async {
    await sl.reset();
    registerViewModels(
      auth: auth,
      classes: classes,
      sessions: sessions,
      attendance: attendance,
      location: location,
      exporter: exporter,
      materials: materials,
      files: files,
    );
  }
}

/// Pumps [home] inside the app theme and router, signed in as [user].
Future<void> pumpScreen(
  WidgetTester tester,
  Widget home, {
  required Fakes fakes,
  AppUser? user,
}) async {
  fakes.auth.current = user;
  await fakes.register();
  final auth = AuthViewModel(
    fakes.auth,
    initial: AuthState(
      status: user == null ? AuthStatus.unauthenticated : AuthStatus.authenticated,
      user: user,
    ),
  );
  await tester.pumpWidget(
    BlocProvider.value(
      value: auth,
      child: MaterialApp(
        theme: AppTheme.dark,
        home: home,
        routes: AppRoutes.routes,
        onGenerateRoute: AppRoutes.onGenerateRoute,
      ),
    ),
  );
}
