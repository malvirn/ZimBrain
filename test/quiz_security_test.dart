import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:supaquiz/features/quiz/data/enums/quiz_categories.dart';
import 'package:supaquiz/features/quiz/data/models/question_model.dart';
import 'package:supaquiz/features/quiz/data/models/quiz_model.dart';

void main() {
  test('server quiz questions decode choices without exposing answer keys', () {
    String encoded(String value) => base64Encode(utf8.encode(value));

    final question = QuestionModel.fromMap({
      'type': encoded('multiple'),
      'difficulty': encoded('easy'),
      'category': encoded('Entertainment: Books'),
      'question': encoded('Who wrote this book?'),
      'answers': [
        encoded('Author A'),
        encoded('Author B'),
        encoded('Author C'),
        encoded('Author D'),
      ],
    });

    expect(question.correctAnswer, isEmpty);
    expect(question.incorrectAnswers, isEmpty);
    expect(question.category, QuizCategory.books);
    expect(question.answers, [
      '(A) Author A',
      '(B) Author B',
      '(C) Author C',
      '(D) Author D',
    ]);
  });

  test('server quiz response preserves the attempt identifier', () {
    String encoded(String value) => base64Encode(utf8.encode(value));

    final quiz = QuizModel.fromMap({
      'attempt_id': 'a5d2b18e-43d4-4f45-9a2a-c08b2b77c0c1',
      'results': [
        {
          'type': encoded('multiple'),
          'difficulty': encoded('easy'),
          'category': encoded('Entertainment: Books'),
          'question': encoded('Question?'),
          'answers': [
            encoded('One'),
            encoded('Two'),
            encoded('Three'),
            encoded('Four'),
          ],
        },
      ],
    });

    expect(quiz.attemptId, 'a5d2b18e-43d4-4f45-9a2a-c08b2b77c0c1');
    expect(quiz.questions, hasLength(1));
    expect(quiz.questions.single.correctAnswer, isEmpty);
  });

  test('public quiz history parses sanitized question choices', () {
    final question = QuestionModel.fromJson({
      'type': 'multiple',
      'difficulty': 'medium',
      'category': 'Entertainment: Books',
      'question': 'Who wrote this book?',
      'answers': ['Author A', 'Author B', 'Author C', 'Author D'],
    });

    expect(question.correctAnswer, isEmpty);
    expect(question.category, QuizCategory.books);
    expect(question.answers, [
      '(A) Author A',
      '(B) Author B',
      '(C) Author C',
      '(D) Author D',
    ]);
  });
}
