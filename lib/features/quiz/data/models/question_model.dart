import '../../../../core/utils/functions/decode_string.dart';
import '../enums/quiz_categories.dart';
import '../enums/quiz_difficulty.dart';
import '../enums/quiz_type.dart';

List<String> _formatAnswers(
  List<dynamic> values, {
  required bool base64Encoded,
}) {
  const letters = ['A', 'B', 'C', 'D'];
  return List<String>.generate(values.length, (index) {
    final value = values[index] as String;
    final decoded = base64Encoded ? decodeString(value) : value;
    return '(${letters[index]}) $decoded';
  });
}

class QuestionModel {
  final QuizType type;
  final QuizDifficulty difficulty;
  final QuizCategory category;
  final String question;
  final String correctAnswer;
  final List<String> incorrectAnswers;

  List<String>? answers;

  QuestionModel({
    required this.type,
    required this.difficulty,
    required this.category,
    required this.question,
    required this.correctAnswer,
    required this.incorrectAnswers,
  });

  /// Loads questions returned by the authenticated quiz-start endpoint.
  /// Correct answers are deliberately not sent to the client.
  factory QuestionModel.fromMap(Map<String, dynamic> map) {
    final rawAnswers = map['answers'];
    final rawIncorrectAnswers = map['incorrect_answers'];

    return QuestionModel(
      type: QuizType.fromValue(decodeString(map['type'] as String)),
      difficulty:
          QuizDifficulty.fromValue(decodeString(map['difficulty'] as String)),
      category: QuizCategory.fromValue(decodeString(map['category'] as String)),
      question: decodeString(map['question'] as String),
      correctAnswer: map['correct_answer'] is String
          ? decodeString(map['correct_answer'] as String)
          : '',
      incorrectAnswers: rawIncorrectAnswers is List
          ? rawIncorrectAnswers
              .map((value) => decodeString(value as String))
              .toList()
          : const [],
    )..answers = rawAnswers is List
        ? _formatAnswers(rawAnswers, base64Encoded: true)
        : null;
  }

  /// Loads a question stored in a public quiz history record.
  factory QuestionModel.fromJson(Map<String, dynamic> source) {
    final rawAnswers = source['answers'];
    final rawIncorrectAnswers = source['incorrect_answers'];
    final categoryValue = source['category'].toString();
    final category = RegExp(r'^\d+$').hasMatch(categoryValue)
        ? QuizCategory.fromId(categoryValue)
        : QuizCategory.fromValue(categoryValue);

    return QuestionModel(
      type: QuizType.fromValue(source['type'] as String),
      difficulty: QuizDifficulty.fromValue(source['difficulty'] as String),
      category: category,
      question: source['question'] as String,
      correctAnswer: source['correct_answer'] as String? ?? '',
      incorrectAnswers: rawIncorrectAnswers is List
          ? List<String>.from(rawIncorrectAnswers)
          : const [],
    )..answers = rawAnswers is List
        ? _formatAnswers(rawAnswers, base64Encoded: false)
        : null;
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'type': type.value,
      'difficulty': difficulty.value,
      'category': category.value,
      'question': question,
      'correct_answer': correctAnswer,
      'incorrect_answers': incorrectAnswers,
    };
  }

  void generateAnswers() {
    if (answers != null && answers!.isNotEmpty) {
      return;
    }

    if (incorrectAnswers.length + 1 <= 2) {
      answers = [
        '(A) True',
        '(B) False',
      ];
      return;
    }

    const letters = ['A', 'B', 'C', 'D'];
    answers = [...incorrectAnswers, correctAnswer]..shuffle();

    for (var i = 0; i < answers!.length; i++) {
      answers![i] = '(${letters[i]}) ${answers![i]}';
    }
  }
}
