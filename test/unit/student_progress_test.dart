import 'package:classtrack/features/attendance/domain/logic/student_progress.dart';
import 'package:flutter_test/flutter_test.dart';

StudentProgress _of(int present, int missed, [List<int> quizzes = const []]) => StudentProgress.of([
      for (var i = 0; i < missed; i++) const SessionMark(status: 'absent'),
      for (var i = 0; i < present; i++) const SessionMark(status: 'present'),
      for (final q in quizzes) SessionMark(status: 'present', quizScore: q),
    ]);

void main() {
  test('one absence is never a warning, even early in the semester', () {
    expect(_of(1, 1).level, RiskLevel.onTrack);
    expect(_of(0, 0).level, RiskLevel.onTrack);
  });

  test('more than 25% absent = at risk; exactly 25% = keep an eye', () {
    expect(_of(5, 2).level, RiskLevel.atRisk); // 28.6%
    expect(_of(6, 2).level, RiskLevel.watch); // 25%
    expect(_of(10, 2).level, RiskLevel.onTrack); // one more is 23%
    expect(_of(5, 2).reasons, ['Missed 2 of 7 sessions']);
  });

  test('a rejected attempt counts as an absence', () {
    final p = StudentProgress.of(const [
      SessionMark(status: 'rejected', quizScore: 5),
      SessionMark(status: 'rejected'),
      SessionMark(status: 'present'),
    ]);
    expect([p.attended, p.missed, p.quizScores.length], [1, 2, 0]);
    expect(p.level, RiskLevel.atRisk);
  });

  test('dropping or low quiz grades = keep an eye', () {
    expect(_of(5, 0, [5, 4, 5]).level, RiskLevel.onTrack);
    expect(_of(5, 0, [5, 5, 2]).reasons.single, contains('dropping'));
    expect(_of(5, 0, [2, 2]).level, RiskLevel.watch);
    expect(_of(5, 0, [1]).level, RiskLevel.onTrack, reason: 'one quiz is not a trend');
    expect(_of(4, 2, [2, 2]).level, RiskLevel.atRisk, reason: 'near the limit and low grades');
  });
}
