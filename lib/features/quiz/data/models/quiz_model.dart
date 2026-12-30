import 'question_model.dart';

class QuizModel {
  final List<QuestionModel> questions;
  final String? attemptId;

  QuizModel({
    required this.questions,
    this.attemptId,
  });

  /// Loads a quiz and its server-created attempt identifier.
  factory QuizModel.fromMap(Map<String, dynamic> map) {
    return QuizModel(
      attemptId: map['attempt_id'] as String?,
      questions: List<QuestionModel>.from(
        (map['results'] as List<dynamic>).map<QuestionModel>(
          (question) => QuestionModel.fromMap(question),
        ),
      ),
    );
  }

  /// Loads a previously completed quiz from the public quiz history.
  factory QuizModel.fromJson(Map<String, dynamic> source) {
    return QuizModel(
      questions: List<QuestionModel>.from(
        (source['questions'] as List<dynamic>).map<QuestionModel>(
          (question) => QuestionModel.fromJson(question),
        ),
      ),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'questions': questions.map((question) => question.toMap()).toList(),
    };
  }
}
