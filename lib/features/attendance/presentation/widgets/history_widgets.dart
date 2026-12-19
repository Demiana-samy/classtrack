import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/core/theme/app_theme.dart';
import 'package:classtrack/features/attendance/presentation/viewmodels/attendance_history_view_model.dart';

/// Present / Rejected / Absent totals.
class HistoryCounters extends StatelessWidget {
  const HistoryCounters({super.key, required this.entries});

  final List<HistoryEntry> entries;

  int _count(String status) => entries.where((e) => e.status == status).length;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _Counter(label: 'Present', value: _count('present'), color: AppColors.success),
        const SizedBox(width: 8),
        _Counter(label: 'Rejected', value: _count('rejected'), color: AppColors.danger),
        const SizedBox(width: 8),
        _Counter(label: 'Absent', value: _count('absent'), color: AppColors.muted),
      ],
    );
  }
}

class _Counter extends StatelessWidget {
  const _Counter({required this.label, required this.value, required this.color});

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              '$value',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: color),
            ),
            Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

/// One session of my attendance.
class HistoryEntryCard extends StatelessWidget {
  const HistoryEntryCard({super.key, required this.entry, this.showClass = true});

  final HistoryEntry entry;

  /// False inside a class page, where the date is the title instead.
  final bool showClass;

  static final _date = DateFormat('d MMM');

  (String, Color) get _status => switch (entry.status) {
        'present' => ('Present', AppColors.success),
        'rejected' => ('Rejected', AppColors.danger),
        _ => ('Absent', AppColors.muted),
      };

  String get _detail {
    final parts = <String>[_date.format(entry.date)];
    if (entry.mode == Modes.quiz && entry.quizScore != null) {
      parts.add('${entry.quizScore}/${AppConstants.quizQuestionCount}');
    } else if (entry.status == 'rejected' && entry.distance != null) {
      parts.add('${entry.distance!.round()} m');
    } else if (entry.status != 'absent') {
      parts.add(entry.mode == Modes.quiz ? 'Quiz' : 'Punch-In');
    }
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final (label, color) = _status;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showClass) ...[
                  Text(entry.className, style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                ],
                Text(
                  _detail,
                  style: showClass
                      ? const TextStyle(color: AppColors.muted, fontSize: 13)
                      : const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
