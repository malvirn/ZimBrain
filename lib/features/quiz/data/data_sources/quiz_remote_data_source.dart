import 'dart:developer';

import 'package:dio/dio.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/utils/constants/strings.dart';
import '../../../../core/utils/errors/exeptions.dart';
import '../../../../core/utils/resources/session_token.dart';
import '../../../../core/utils/resources/supabase.dart';
import '../models/quiz_info_model.dart';
import '../models/quiz_model.dart';
import '../params/quiz_params.dart';

abstract class QuizRemoteDataSource {
  Future<QuizModel> getQuiz({required QuizParams params});

  Future<QuizInfoModel> uploadQuizToDatabase({
    required QuizModel quiz,
    required QuizInfoModel quizInfo,
    required List<String?> answers,
  });

  Future<void> loadSessionToken();
}

class QuizRemoteDataSourceImpl implements QuizRemoteDataSource {
  final Dio dio;

  QuizRemoteDataSourceImpl({
    required this.dio,
  });

  @override
  Future<QuizModel> getQuiz({
    required QuizParams params,
  }) async {
    try {
      final response = await supabase.functions.invoke(
        'start-quiz',
        body: params.toMap(),
      );

      if (response.status != 200) {
        throw ServerException(
          message: 'Unable to start quiz. Please try again.',
        );
      }

      return QuizModel.fromMap(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on ServerException {
      rethrow;
    } catch (error, stackTrace) {
      log('Error starting verified quiz', error: error, stackTrace: stackTrace);
      throw const ServerException(
        message: 'Unable to start quiz. Please try again.',
      );
    }
  }

  /// Submits answer selections to the server. The server owns the answer key
  /// and calculates the authoritative score.
  @override
  Future<QuizInfoModel> uploadQuizToDatabase({
    required QuizModel quiz,
    required QuizInfoModel quizInfo,
    required List<String?> answers,
  }) async {
    final attemptId = quiz.attemptId;
    if (attemptId == null) {
      return quizInfo;
    }

    try {
      final response = await supabase.functions.invoke(
        'submit-quiz',
        body: {
          'attempt_id': attemptId,
          'answers': answers,
          'name': quizInfo.name,
        },
      );

      if (response.status != 200) {
        throw const ServerException(
          message: 'Your quiz result could not be saved. Please retry.',
        );
      }

      final result = Map<String, dynamic>.from(response.data as Map);
      return quizInfo.copyWith(
        totalPoints: (result['totalPoints'] as num).toInt(),
        correct: (result['correct'] as num).toInt(),
        incorrect: (result['incorrect'] as num).toInt(),
        skipped: (result['skipped'] as num).toInt(),
      );
    } on ServerException {
      rethrow;
    } catch (error, stackTrace) {
      log('Error submitting verified quiz',
          error: error, stackTrace: stackTrace);
      throw const ServerException(
        message: 'Your quiz result could not be saved. Please retry.',
      );
    }
  }

  @override
  Future<void> loadSessionToken() async {
    try {
      final response = await dio.get(kTokenRequestUrl);

      if (response.statusCode == 200) {
        sessionToken = response.data['token'] as String;
      } else {
        throw const ServerException(message: 'Failed to get session token');
      }
    } catch (error, stackTrace) {
      log('Error with getSessionToken',
          error: error, stackTrace: stackTrace);
      throw const ServerException(message: 'Failed to get session token');
    }
  }
}
