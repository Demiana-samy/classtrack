import 'package:classtrack/features/quiz/domain/entities/quiz_question.dart';

/// [QuizQuestion] <-> Firestore map.
class QuizQuestionModel {
  const QuizQuestionModel._();

  /// `questions/{order}`: everything except the correct answer, which goes to
  /// `private/answers`.
  static Map<String, dynamic> toStudentMap(int order, QuizQuestion q) => {
        'order': order,
        'text': q.text.trim(),
        'options': q.options.map((o) => o.trim()).toList(),
      };

  /// `questions/{i}` as students read it: no answer inside, so `correctIndex` is hidden.
  static QuizQuestion fromStudentMap(Map<String, dynamic> m) => QuizQuestion(
        text: m['text'] as String? ?? '',
        options: List<String>.from(m['options'] as List? ?? const []),
        correctIndex: QuizQuestion.hiddenAnswer,
      );
}
