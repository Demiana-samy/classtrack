import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:classtrack/core/di/injection.dart';
import 'package:classtrack/core/theme/app_theme.dart';
import 'package:classtrack/core/widgets/error_view.dart';
import 'package:classtrack/features/attendance/presentation/viewmodels/attendance_history_view_model.dart';
import 'package:classtrack/features/attendance/presentation/widgets/history_widgets.dart';
import 'package:classtrack/features/attendance/presentation/widgets/live_session_card.dart';
import 'package:classtrack/features/attendance/presentation/widgets/progress_widgets.dart';
import 'package:classtrack/features/auth/presentation/viewmodels/auth_view_model.dart';
import 'package:classtrack/features/classes/presentation/viewmodels/student_classes_view_model.dart';
import 'package:classtrack/features/materials/presentation/widgets/materials_section.dart';

/// One class, as the student sees it: its running session or quiz on top,
/// then the lectures and my attendance in this class.
class StudentClassScreen extends StatelessWidget {
  const StudentClassScreen({super.key, required this.classId});

  final String classId;

  @override
  Widget build(BuildContext context) {
    final studentId = context.read<AuthViewModel>().state.user?.id ?? '';
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => sl<StudentClassesViewModel>()..init(studentId)),
        BlocProvider(create: (_) => sl<AttendanceHistoryViewModel>()..load(studentId)),
      ],
      child: _StudentClassView(classId: classId, studentId: studentId),
    );
  }
}

class _StudentClassView extends StatelessWidget {
  const _StudentClassView({required this.classId, required this.studentId});

  final String classId;
  final String studentId;

  Set<String> _liveIds(StudentClassesState s) => {
        for (final x in s.liveSessions)
          if (x.classId == classId) x.id
      };

  @override
  Widget build(BuildContext context) {
    void reloadHistory() => context.read<AttendanceHistoryViewModel>().load(studentId);

    return BlocConsumer<StudentClassesViewModel, StudentClassesState>(
      // A session just ended: it moves from "active" to the list below.
      listenWhen: (before, after) => _liveIds(before).difference(_liveIds(after)).isNotEmpty,
      listener: (_, __) => reloadHistory(),
      builder: (context, state) {
        final live = state.liveSessions.where((s) => s.classId == classId);
        return Scaffold(
          appBar: AppBar(title: Text(state.classNameOf(classId))),
          body: switch (state.status) {
            StudentClassesStatus.loading => const Center(child: CircularProgressIndicator()),
            StudentClassesStatus.error => ErrorView(
                message: state.error ?? 'Could not load this class.',
                onRetry: context.read<StudentClassesViewModel>().retry,
              ),
            StudentClassesStatus.ready => RefreshIndicator(
                onRefresh: () => context.read<AttendanceHistoryViewModel>().load(studentId),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  children: [
                    BlocBuilder<AttendanceHistoryViewModel, AttendanceHistoryState>(
                      builder: (_, history) =>
                          StudentReminderCard(progress: history.progressIn(classId)),
                    ),
                    if (live.isEmpty)
                      const Text(
                        'No session or quiz is running now.',
                        style: TextStyle(color: AppColors.muted),
                      ),
                    for (final s in live)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: LiveSessionCard(
                          session: s,
                          className: state.classNameOf(classId),
                          remaining: s.remainingAt(state.now),
                        ),
                      ),
                    const SizedBox(height: 16),
                    const Text('Lectures', style: TextStyle(color: AppColors.muted)),
                    const SizedBox(height: 8),
                    MaterialsSection(classId: classId),
                    const SizedBox(height: 16),
                    const Text('My attendance', style: TextStyle(color: AppColors.muted)),
                    const SizedBox(height: 8),
                    _ClassHistory(classId: classId, onRetry: reloadHistory),
                  ],
                ),
              ),
          },
        );
      },
    );
  }
}

class _ClassHistory extends StatelessWidget {
  const _ClassHistory({required this.classId, required this.onRetry});

  final String classId;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AttendanceHistoryViewModel, AttendanceHistoryState>(
      builder: (context, state) {
        final entries = state.ofClass(classId);
        if (state.status == HistoryStatus.error) {
          return ErrorView(
            message: state.error ?? 'Could not load your attendance.',
            onRetry: onRetry,
          );
        }
        if (state.status == HistoryStatus.loading && entries.isEmpty) {
          return const Center(
            child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()),
          );
        }
        return Column(
          children: [
            HistoryCounters(entries: entries),
            const SizedBox(height: 12),
            if (entries.isEmpty)
              const Text(
                'No sessions yet. Your attendance shows here after each session.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.muted, height: 1.4),
              ),
            for (final e in entries) HistoryEntryCard(entry: e, showClass: false),
          ],
        );
      },
    );
  }
}
