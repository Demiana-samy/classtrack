import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:classtrack/core/animations/fade_slide_in.dart';
import 'package:classtrack/features/classes/presentation/widgets/join_code_card.dart';
import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/core/di/injection.dart';
import 'package:classtrack/core/router/app_routes.dart';
import 'package:classtrack/core/theme/app_theme.dart';
import 'package:classtrack/core/widgets/error_view.dart';
import 'package:classtrack/core/widgets/primary_button.dart';
import 'package:classtrack/core/widgets/status_chip.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_session.dart';
import 'package:classtrack/features/attendance/domain/logic/class_report.dart';
import 'package:classtrack/features/attendance/domain/logic/student_progress.dart';
import 'package:classtrack/features/attendance/presentation/widgets/progress_widgets.dart';
import 'package:classtrack/features/auth/presentation/viewmodels/auth_view_model.dart';
import 'package:classtrack/features/classes/domain/entities/student_info.dart';
import 'package:classtrack/features/classes/presentation/viewmodels/class_details_view_model.dart';
import 'package:classtrack/features/materials/presentation/widgets/materials_section.dart';

/// #6 Class Details — owner: Member 1
class ClassDetailsScreen extends StatelessWidget {
  const ClassDetailsScreen({super.key, required this.classId});

  final String classId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<ClassDetailsViewModel>()
        ..init(classId, teacherId: context.read<AuthViewModel>().state.user?.id ?? ''),
      child: _ClassDetailsView(classId: classId),
    );
  }
}

class _ClassDetailsView extends StatelessWidget {
  const _ClassDetailsView({required this.classId});

  final String classId;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ClassDetailsViewModel, ClassDetailsState>(
      builder: (context, state) {
        switch (state.status) {
          case ClassDetailsStatus.loading:
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          case ClassDetailsStatus.notFound:
            return Scaffold(
              appBar: AppBar(),
              body: const ErrorView(
                title: 'Class not found',
                message: 'This class does not exist or is not yours.',
              ),
            );
          case ClassDetailsStatus.error:
            return Scaffold(
              appBar: AppBar(),
              body: ErrorView(message: state.error ?? 'Could not load this class.'),
            );
          case ClassDetailsStatus.ready:
            break;
        }
        final info = state.info!;
        return DefaultTabController(
          length: 3,
          child: Scaffold(
            appBar: AppBar(
              title: Text(info.name),
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(96),
                child: Column(
                  children: [
                    _CodeRow(code: info.joinCode, semester: info.semester),
                    Container(
                      margin: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: AppColors.card,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: TabBar(
                        dividerColor: Colors.transparent,
                        indicatorSize: TabBarIndicatorSize.tab,
                        indicator: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        labelColor: Colors.white,
                        unselectedLabelColor: AppColors.muted,
                        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                        tabs: [
                          Tab(height: 36, text: 'Students (${state.students.length})'),
                          Tab(height: 36, text: 'Sessions (${state.sessions.length})'),
                          const Tab(height: 36, text: 'Lectures'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            body: SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: TabBarView(
                      children: [
                        _StudentsTab(students: state.students, report: state.report),
                        _SessionsTab(sessions: state.sessions),
                        SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                          child: MaterialsSection(classId: classId, canEdit: true),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: PrimaryButton(
                      label: 'Start session',
                      onPressed: () async {
                        final vm = context.read<ClassDetailsViewModel>();
                        await Navigator.of(context)
                            .pushNamed(AppRoutes.startSession, arguments: classId);
                        await vm.refreshReport();
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CodeRow extends StatelessWidget {
  const _CodeRow({required this.code, required this.semester});

  final String code;
  final String semester;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          if (semester.isNotEmpty) Text(semester, style: const TextStyle(color: AppColors.muted)),
          const Spacer(),
          Text('Code $code', style: const TextStyle(color: AppColors.success, letterSpacing: 1)),
          IconButton(
            tooltip: 'Copy join code',
            icon: const Icon(Icons.copy, size: 18, color: AppColors.success),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: code));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(backgroundColor: AppColors.card, content: Text('Join code $code copied')),
              );
            },
          ),
          IconButton(
            tooltip: 'Show join QR code',
            icon: const Icon(Icons.qr_code_2, color: AppColors.success),
            onPressed: () => showJoinQr(context, code),
          ),
        ],
      ),
    );
  }
}

class _StudentsTab extends StatelessWidget {
  const _StudentsTab({required this.students, required this.report});

  final List<StudentInfo> students;
  final ClassReport? report;

  @override
  Widget build(BuildContext context) {
    if (students.isEmpty) {
      return const _Empty(
        icon: Icons.group_outlined,
        text: 'No students yet. Share the join code so they can join.',
      );
    }
    RiskLevel level(StudentInfo s) => report?.progressOf(s.id)?.level ?? RiskLevel.onTrack;
    // Students who need attention first; the rest stay sorted by name.
    final sorted = [
      for (final l in RiskLevel.values.reversed) ...students.where((s) => level(s) == l),
    ];
    final flagged = sorted.where((s) => level(s) != RiskLevel.onTrack).length;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      itemCount: sorted.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) return _AttentionCard(count: flagged);
        final s = sorted[i - 1];
        final row = report?.rows.where((r) => r.student.id == s.id).firstOrNull;
        return FadeSlideIn(
          key: ValueKey(s.id),
          index: i - 1,
          child: _StudentTile(student: s, row: row),
        );
      },
    );
  }
}

class _AttentionCard extends StatelessWidget {
  const _AttentionCard({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: count == 0
          ? const SizedBox(width: double.infinity)
          : Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.warning.withValues(alpha: 0.22), AppColors.card],
                ),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.favorite_outline, color: AppColors.warning),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          count == 1
                              ? '1 student needs attention'
                              : '$count students need attention',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const Text(
                          'Absence or quiz grades. Tap a student to see why.',
                          style: TextStyle(color: AppColors.muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _StudentTile extends StatelessWidget {
  const _StudentTile({required this.student, required this.row});

  final StudentInfo student;
  final ClassReportRow? row;

  @override
  Widget build(BuildContext context) {
    final p = row?.progress;
    final details = [
      if (student.studentNumber.isNotEmpty) student.studentNumber,
      if (p != null && p.sessions > 0) 'attended ${p.attended}/${p.sessions}',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: p == null || p.sessions == 0 ? null : () => showStudentProgress(context, row!),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: AppColors.primaryDark,
                  child: Text(
                    student.name.isEmpty ? '?' : student.name[0].toUpperCase(),
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(student.name),
                      if (details.isNotEmpty)
                        Text(details, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                    ],
                  ),
                ),
                if (p != null && p.level != RiskLevel.onTrack) RiskChip(level: p.level),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ExportButton extends StatelessWidget {
  const _ExportButton();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.success,
          side: const BorderSide(color: AppColors.success),
          minimumSize: const Size.fromHeight(46),
        ),
        onPressed: () async {
          final messenger = ScaffoldMessenger.of(context);
          final message = await context.read<ClassDetailsViewModel>().exportExcel();
          if (message != null) {
            messenger.showSnackBar(
              SnackBar(backgroundColor: AppColors.card, content: Text(message)),
            );
          }
        },
        icon: const Icon(Icons.table_chart_outlined),
        label: const Text('All sessions in one Excel file'),
      ),
    );
  }
}

class _SessionsTab extends StatelessWidget {
  const _SessionsTab({required this.sessions});

  final List<AttendanceSession> sessions;

  static final _date = DateFormat('d MMM · HH:mm');

  @override
  Widget build(BuildContext context) {
    if (sessions.isEmpty) {
      return const _Empty(
        icon: Icons.event_note_outlined,
        text: 'No sessions yet. Tap "Start session" in class.',
      );
    }
    final now = DateTime.now();
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      itemCount: sessions.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) return const _ExportButton();
        final s = sessions[i - 1];
        final live = s.isOpenAt(now);
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () async {
                final vm = context.read<ClassDetailsViewModel>();
                await Navigator.of(context).pushNamed(
                  live ? AppRoutes.liveDashboard : AppRoutes.sessionResults,
                  arguments: s.id,
                );
                await vm.refreshReport();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Icon(
                      s.mode == Modes.quiz ? Icons.quiz_outlined : Icons.touch_app_outlined,
                      color: AppColors.muted,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_date.format(s.startTime)),
                          Text(
                            '${s.mode == Modes.quiz ? 'Quiz' : 'Punch-In'} · ${s.radius} m',
                            style: const TextStyle(color: AppColors.muted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    live
                        ? const StatusChip(label: 'Live', color: AppColors.success)
                        : const Icon(Icons.chevron_right, color: AppColors.muted),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: AppColors.muted),
            const SizedBox(height: 10),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
          ],
        ),
      ),
    );
  }
}
