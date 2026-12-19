import 'package:classtrack/features/quiz/data/models/quiz_question_model.dart';
import 'package:classtrack/features/quiz/domain/entities/quiz_question.dart';
import 'package:flutter_test/flutter_test.dart';

QuizQuestion _q({
  String text = 'Question',
  List<String> options = const ['A', 'B', 'C', 'D'],
  int correctIndex = 0,
}) =>
    QuizQuestion(text: text, options: options, correctIndex: correctIndex);

List<QuizQuestion> _five() => List.generate(5, (i) => _q(text: 'Q${i + 1}', correctIndex: i % 4));

void main() {
  group('QuizDraftValidator (5 questions, 4 options, one correct)', () {
    test('exactly 5 valid questions pass', () {
      expect(QuizDraftValidator.isValid(_five()), isTrue);
      expect(QuizDraftValidator.validate(_five()), isEmpty);
    });

    test('4 or 6 questions fail', () {
      expect(QuizDraftValidator.validate([_q()]), contains('Quiz needs exactly 5 questions'));
      expect(QuizDraftValidator.isValid([..._five(), _q()]), isFalse);
    });

    test('empty text, empty option, wrong option count and bad answer fail', () {
      final errors = QuizDraftValidator.validate([
        _q(text: '  '),
        _q(options: const ['A', 'B', '', 'D']),
        _q(correctIndex: 4),
        _q(options: const ['only-one']),
        _q(),
      ]);
      expect(errors, contains('Question 1 text is required'));
      expect(errors, contains('Question 2 option 3 is required'));
      expect(errors, contains('Question 3 must mark a valid correct option'));
      expect(errors, contains('Question 4 must have 4 options'));
    });
  });

  group('QuizScorer (score out of 5)', () {
    final questions = _five(); // answers: 0,1,2,3,0

    test('all correct = 5/5', () {
      expect(QuizScorer.score(questions, [0, 1, 2, 3, 0]), 5);
    });

    test('two wrong = 3/5', () {
      expect(QuizScorer.score(questions, [0, 1, 2, 0, 1]), 3);
    });

    test('saved answers are marked with the answer key', () {
      expect(QuizScorer.countCorrect([0, 1, 2, 3, 0], [0, 1, 2, 3, 0]), 5);
      expect(QuizScorer.countCorrect([0, 1, 2, 3, 0], [1, 1, 2, 0, 0]), 3);
    });

    test('unanswered questions score 0', () {
      expect(QuizScorer.score(questions, [null, null, null, null, null]), 0);
    });
  });

  group('QuizQuestionModel (Firestore mapping)', () {
    test('the question students can read is saved without the answer', () {
      final map = QuizQuestionModel.toStudentMap(3, _q(correctIndex: 2));
      expect(map.keys.toSet(), {'order', 'text', 'options'});
      expect(map['order'], 3);
    });

    test('a student copy never contains the answer', () {
      final q = QuizQuestionModel.fromStudentMap({
        'text': 'What protocol is used by HTTP?',
        'options': ['TCP', 'UDP', 'ICMP', 'ARP'],
        'correctIndex': 0, // even if it leaked, it is ignored
      });
      expect(q.correctIndex, QuizQuestion.hiddenAnswer);
      expect(q.options, hasLength(4));
    });
  });
}
