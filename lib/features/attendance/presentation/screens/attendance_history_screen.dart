import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:classtrack/core/di/injection.dart';
import 'package:classtrack/core/theme/app_theme.dart';
import 'package:classtrack/core/widgets/error_view.dart';
import 'package:classtrack/features/auth/presentation/viewmodels/auth_view_model.dart';
import 'package:classtrack/features/attendance/presentation/viewmodels/attendance_history_view_model.dart';
import 'package:classtrack/features/attendance/presentation/widgets/history_widgets.dart';

/// #16 Attendance History — owner: Member 2
class AttendanceHistoryScreen extends StatelessWidget {
  const AttendanceHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final studentId = context.read<AuthViewModel>().state.user?.id ?? '';
    return BlocProvider(
      create: (_) => sl<AttendanceHistoryViewModel>()..load(studentId),
      child: _HistoryView(studentId: studentId),
    );
  }
}

class _HistoryView extends StatelessWidget {
  const _HistoryView({required this.studentId});

  final String studentId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My attendance')),
      body: BlocBuilder<AttendanceHistoryViewModel, AttendanceHistoryState>(
        builder: (context, state) {
          final cubit = context.read<AttendanceHistoryViewModel>();
          switch (state.status) {
            case HistoryStatus.loading:
              return const Center(child: CircularProgressIndicator());
            case HistoryStatus.error:
              return ErrorView(
                message: state.error ?? 'Could not load your attendance.',
                onRetry: () => cubit.load(studentId),
              );
            case HistoryStatus.ready:
              break;
          }

          return RefreshIndicator(
            onRefresh: () => cubit.load(studentId),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                HistoryCounters(entries: state.entries),
                const SizedBox(height: 16),
                if (state.entries.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 40),
                    child: Text(
                      'No sessions yet. Your attendance shows here after each session.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted, height: 1.4),
                    ),
                  )
                else
                  for (final e in state.entries) HistoryEntryCard(entry: e),
              ],
            ),
          );
        },
      ),
    );
  }
}
