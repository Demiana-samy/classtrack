import 'package:classtrack/features/quiz/domain/entities/quiz_question.dart';

/// [QuizQuestion] <-> map sent to / read from Firestore.
class QuizQuestionModel {
  const QuizQuestionModel._();

  /// Payload for the `startSession` Cloud Function (teacher, includes the answer).
  static Map<String, dynamic> toMap(QuizQuestion q) => {
        'text': q.text,
        'options': q.options,
        'correctIndex': q.correctIndex,
      };

  /// `questions/{i}` as students read it: no answer inside, so `correctIndex` is hidden.
  static QuizQuestion fromStudentMap(Map<String, dynamic> m) => QuizQuestion(
        text: m['text'] as String? ?? '',
        options: List<String>.from(m['options'] as List? ?? const []),
        correctIndex: QuizQuestion.hiddenAnswer,
      );
}
