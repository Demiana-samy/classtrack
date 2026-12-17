import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:classtrack/core/theme/app_theme.dart';
import 'package:classtrack/core/widgets/app_logo.dart';
import 'package:classtrack/core/widgets/error_view.dart';
import 'package:classtrack/features/auth/presentation/viewmodels/auth_view_model.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: BlocBuilder<AuthViewModel, AuthState>(
        builder: (context, state) {
          if (state.status == AuthStatus.failed) {
            return ErrorView(
              title: 'Could not start',
              message: state.error ?? 'Could not load your account.',
              onRetry: () => context.read<AuthViewModel>().start(),
            );
          }
          return const SafeArea(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppLogo(size: 96),
                  SizedBox(height: 20),
                  Text(
                    'ClassTrack',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w600),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Attendance, verified.',
                    style: TextStyle(color: AppColors.muted, fontSize: 16),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
