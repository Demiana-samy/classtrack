import 'package:flutter/material.dart';

import 'package:classtrack/features/auth/presentation/viewmodels/auth_view_model.dart';
import 'package:classtrack/core/router/app_routes.dart';

export 'app_routes.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

void syncAuthRoute(AuthState state) {
  final navigator = appNavigatorKey.currentState;
  if (navigator == null) return;

  final route = switch (state.status) {
    AuthStatus.unknown || AuthStatus.failed => AppRoutes.splash,
    AuthStatus.unauthenticated => AppRoutes.login,
    AuthStatus.authenticated =>
      state.user!.isTeacher ? AppRoutes.teacherHome : AppRoutes.studentHome,
  };

  navigator.pushNamedAndRemoveUntil(route, (route) => false);
}
