import 'package:classtrack/core/theme/app_theme.dart';
import 'package:classtrack/core/utils/app_strings.dart';
import 'package:classtrack/features/quiz/presentation/screens/quiz_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_data.dart';

void main() {
  testWidgets('the quiz cannot be submitted until all 5 questions are answered', (tester) async {
    List<int>? submitted;
    final questions = fiveQuestions();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: QuizScreen(questions: questions, onSubmit: (a) => submitted = a),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Question 1 of 5'), findsOneWidget);

    // Next without an answer is blocked.
    await tester.tap(find.text(AppStrings.saveAndNext));
    await tester.pump();
    expect(find.text(AppStrings.selectAnswerToContinue), findsOneWidget);
    expect(find.text('Question 1 of 5'), findsOneWidget);
    ScaffoldMessenger.of(tester.element(find.byType(QuizScreen))).clearSnackBars();
    await tester.pumpAndSettle();

    // Answer questions 1-4.
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text(questions[i].options[i % 4]));
      await tester.pump();
      await tester.tap(find.text(AppStrings.saveAndNext));
      await tester.pumpAndSettle();
    }
    expect(find.text('Question 5 of 5'), findsOneWidget);

    // Submit on question 5 without an answer: still blocked.
    await tester.tap(find.text(AppStrings.submit));
    await tester.pump();
    expect(submitted, isNull);
    expect(find.text(AppStrings.selectAnswerToContinue), findsOneWidget);
    ScaffoldMessenger.of(tester.element(find.byType(QuizScreen))).clearSnackBars();
    await tester.pumpAndSettle();

    await tester.tap(find.text(questions[4].options[2]));
    await tester.pump();
    await tester.tap(find.text(AppStrings.submit));
    await tester.pump();
    expect(submitted, [0, 1, 2, 3, 2]);
  });
}
