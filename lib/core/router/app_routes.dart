import 'package:classtrack/features/quiz/domain/entities/quiz_question.dart';
import 'package:flutter/material.dart';

import 'package:classtrack/features/attendance/presentation/screens/active_session_screen.dart';
import 'package:classtrack/features/attendance/presentation/screens/attendance_history_screen.dart';
import 'package:classtrack/features/attendance/presentation/screens/live_dashboard_screen.dart';
import 'package:classtrack/features/attendance/presentation/screens/result_screen.dart';
import 'package:classtrack/features/attendance/presentation/screens/session_results_screen.dart';
import 'package:classtrack/features/attendance/presentation/screens/start_session_screen.dart';
import 'package:classtrack/features/auth/presentation/screens/login_screen.dart';
import 'package:classtrack/features/auth/presentation/screens/profile_screen.dart';
import 'package:classtrack/features/auth/presentation/screens/register_screen.dart';
import 'package:classtrack/features/auth/presentation/screens/splash_screen.dart';
import 'package:classtrack/features/classes/presentation/screens/class_details_screen.dart';
import 'package:classtrack/features/classes/presentation/screens/create_class_screen.dart';
import 'package:classtrack/features/classes/presentation/screens/join_class_screen.dart';
import 'package:classtrack/features/classes/presentation/screens/student_class_screen.dart';
import 'package:classtrack/features/classes/presentation/screens/student_home_screen.dart';
import 'package:classtrack/features/classes/presentation/screens/teacher_home_screen.dart';
import 'package:classtrack/features/quiz/presentation/screens/quiz_build_screen.dart';
import 'package:classtrack/features/quiz/presentation/screens/quiz_screen.dart';

/// Named routes for every screen. Navigate with [Navigator.pushNamed].
class AppRoutes {
  static const splash = 'splash';
  static const login = 'login';
  static const register = 'register';
  static const profile = 'profile';

  static const teacherHome = 'teacher';
  static const createClass = 'teacher/create-class';
  static const classDetails = 'teacher/class';
  static const startSession = 'teacher/start-session';
  static const quizBuilder = 'teacher/quiz-builder';
  static const liveDashboard = 'teacher/live';
  static const sessionResults = 'teacher/results';

  static const studentHome = 'student';
  static const joinClass = 'student/join';
  static const studentClass = 'student/class';
  static const activeSession = 'student/session';
  static const quiz = 'student/quiz';
  static const result = 'student/result';
  static const attendanceHistory = 'student/history';

  static Map<String, WidgetBuilder> routes = {
    splash: (context) => const SplashScreen(),
    login: (context) => const LoginScreen(),
    register: (context) => const RegisterScreen(),
    profile: (context) => const ProfileScreen(),
    teacherHome: (context) => const TeacherHomeScreen(),
    createClass: (context) => const CreateClassScreen(),
    studentHome: (context) => const StudentHomeScreen(),
    joinClass: (context) => const JoinClassScreen(),
    attendanceHistory: (context) => const AttendanceHistoryScreen(),
  };

  /// Builds screens that need route arguments.
  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case classDetails:
        return _page(
          settings,
          ClassDetailsScreen(classId: _stringArg(settings.arguments) ?? ''),
        );
      case startSession:
        final args = _mapArg(settings.arguments);
        return _page(
          settings,
          StartSessionScreen(
            classId: _stringFrom(args, 'classId') ?? _stringArg(settings.arguments) ?? '',
            questions: _questionsArg(args?['questions']),
          ),
        );
      case quizBuilder:
        return _page(
          settings,
          QuizBuilderScreen(classId: _stringArg(settings.arguments)),
        );
      case liveDashboard:
        return _page(
          settings,
          LiveDashboardScreen(sessionId: _stringArg(settings.arguments) ?? ''),
        );
      case sessionResults:
        return _page(
          settings,
          SessionResultsScreen(sessionId: _stringArg(settings.arguments) ?? ''),
        );
      case studentClass:
        return _page(
          settings,
          StudentClassScreen(classId: _stringArg(settings.arguments) ?? ''),
        );
      case activeSession:
        return _page(
          settings,
          ActiveSessionScreen(sessionId: _stringArg(settings.arguments) ?? ''),
        );
      case quiz:
        final args = _mapArg(settings.arguments);
        return _page(
          settings,
          QuizScreen(
            sessionId: _stringFrom(args, 'sessionId') ?? _stringArg(settings.arguments),
            questions: _questionsArg(args?['questions']),
          ),
        );
      case result:
        return _page(settings, _resultFromArgs(settings.arguments));
      default:
        return null;
    }
  }

  static MaterialPageRoute<dynamic> _page(RouteSettings settings, Widget child) {
    return MaterialPageRoute<dynamic>(
      settings: settings,
      builder: (_) => child,
    );
  }

  static String? _stringArg(Object? arguments) => arguments is String ? arguments : null;

  static Map<String, dynamic>? _mapArg(Object? arguments) =>
      arguments is Map ? Map<String, dynamic>.from(arguments) : null;

  static String? _stringFrom(Map<String, dynamic>? arguments, String key) =>
      arguments?[key] as String?;

  static List<QuizQuestion>? _questionsArg(Object? value) {
    if (value is List<QuizQuestion>) return value;
    if (value is List) return value.whereType<QuizQuestion>().toList();
    return null;
  }

  static ResultScreen _resultFromArgs(Object? arguments) {
    if (arguments is ResultArgs) {
      return ResultScreen(
        accepted: arguments.accepted,
        reason: arguments.reason,
        distance: arguments.distance,
        radius: arguments.radius,
        scoreLater: arguments.scoreLater,
      );
    }
    final map = _mapArg(arguments);
    return ResultScreen(
      accepted: map?['accepted'] == true,
      reason: map?['reason'] as String?,
      distance: _doubleFrom(map?['distance']),
      radius: _intFrom(map?['radius']),
    );
  }

  static double? _doubleFrom(Object? value) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  static int? _intFrom(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }
}
