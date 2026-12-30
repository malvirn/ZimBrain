import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../../core/utils/errors/failure.dart';
import '../../../../core/utils/resources/session_token.dart';
import '../../data/data_sources/quiz_remote_data_source.dart';
import '../../data/models/question_model.dart';
import '../../data/models/quiz_info_model.dart';
import '../../data/models/quiz_model.dart';
import '../../data/params/quiz_params.dart';
import '../../data/repositories/quiz_repository_impl.dart';

class QuizProvider extends ChangeNotifier {
  QuizModel? quiz;
  QuizInfoModel quizInfo = QuizInfoModel.empty();
  Failure? failure;
  final List<String?> _answers = [];

  QuizProvider({
    this.quiz,
    this.failure,
  });

  Future<void> eitherFailureOrQuiz({QuizParams? params}) async {
    final repo = QuizRepositoryImpl(
      remoteDataSource: QuizRemoteDataSourceImpl(dio: Dio()),
    );

    if (sessionToken == null) {
      await repo.loadSessionToken();
    }

    final failureOrQuiz = await repo.getQuiz(
      params: params ??
          QuizParams(
            sessionToken: sessionToken,
          ),
    );

    failureOrQuiz.fold(
      (failure) {
        this.failure = failure;
        quiz = null;
        quizInfo = QuizInfoModel.empty();
        _answers.clear();
        notifyListeners();
      },
      (loadedQuiz) {
        quiz = loadedQuiz;
        _answers
          ..clear()
          ..addAll(List<String?>.filled(loadedQuiz.questions.length, null));
        quizInfo = QuizInfoModel.empty().copyWith(
          time: Stopwatch()..start(),
          name: 'Random',
        );
        failure = null;
        _generateAnswers();
        notifyListeners();
      },
    );
  }

  void setQuiz(QuizModel quiz, {String name = 'Random'}) {
    this.quiz = quiz;
    _answers
      ..clear()
      ..addAll(List<String?>.filled(quiz.questions.length, null));
    quizInfo = QuizInfoModel.empty().copyWith(
      time: Stopwatch()..start(),
      name: name,
    );
    failure = null;
    _generateAnswers();
    notifyListeners();
  }

  /// Records the selected option. Remote quiz correctness is intentionally
  /// unknown to the client and is calculated by Supabase at submission time.
  void answerCurrentQuestion(String? answer) {
    final currentIndex = quizInfo.currentQuestion;
    final currentQuiz = quiz;
    if (currentQuiz == null || currentIndex >= currentQuiz.questions.length) {
      return;
    }

    _answers[currentIndex] = answer;

    var correct = quizInfo.correct;
    var incorrect = quizInfo.incorrect;
    var skipped = quizInfo.skipped;
    var totalPoints = quizInfo.totalPoints;

    if (answer == null) {
      skipped++;
    } else if (currentQuiz.attemptId == null) {
      final isCorrect =
          answer == currentQuiz.questions[currentIndex].correctAnswer;
      if (isCorrect) {
        correct++;
        totalPoints += 2;
      } else {
        incorrect++;
        totalPoints--;
      }
    }

    quizInfo = quizInfo.copyWith(
      currentQuestion: currentIndex + 1,
      correct: correct,
      incorrect: incorrect,
      skipped: skipped,
      totalPoints: totalPoints,
    );
    notifyListeners();
  }

  /// Sends only answer selections. Supabase calculates and stores the score.
  Future<void> uploadQuizToDatabase() async {
    final currentQuiz = quiz;
    if (currentQuiz == null) {
      failure = ServerFailure(errorMessage: 'No quiz to submit.');
      notifyListeners();
      return;
    }

    // Locally created practice quizzes are not eligible for leaderboard points.
    if (currentQuiz.attemptId == null) {
      failure = null;
      return;
    }

    final failureOrResult = await QuizRepositoryImpl(
      remoteDataSource: QuizRemoteDataSourceImpl(dio: Dio()),
    ).uploadQuizToDatabase(
      quiz: currentQuiz,
      quizInfo: quizInfo,
      answers: List<String?>.unmodifiable(_answers),
    );

    failureOrResult.fold(
      (failure) {
        this.failure = failure;
      },
      (verifiedResult) {
        quizInfo = verifiedResult;
        failure = null;
      },
    );
    notifyListeners();
  }

  void updateQuizInfo({
    Stopwatch? time,
    String? name,
    int? totalPoints,
    int? correct,
    int? incorrect,
    int? skipped,
    int? currentQuestion,
  }) {
    quizInfo = quizInfo.copyWith(
      time: time,
      name: name,
      totalPoints: totalPoints,
      correct: correct,
      incorrect: incorrect,
      skipped: skipped,
      currentQuestion: currentQuestion,
    );
    notifyListeners();
  }

  void _generateAnswers() {
    final currentQuiz = quiz;
    if (currentQuiz == null) return;

    for (final question in currentQuiz.questions) {
      question.generateAnswers();
    }
  }
}
