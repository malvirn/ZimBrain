import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:provider/provider.dart';

import '../../../../core/config/router/app_router.dart';
import '../../../../core/utils/constants/numbers.dart';
import '../../../../core/utils/functions/calculate_max_width.dart';
import '../../../../core/widgets/custom_elevated_button.dart';
import '../provider/quiz_provider.dart';
import '../widgets/answer_container.dart';
import '../widgets/info_box.dart';

@RoutePage()
class QuizPage extends HookWidget {
  const QuizPage({super.key});

  @override
  Widget build(BuildContext context) {
    final quizProvider = context.watch<QuizProvider>();

    if (quizProvider.quizInfo.currentQuestion >=
        (quizProvider.quiz?.questions.length ?? 0)) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final selectedAnswer = useState<String>('');
    final isFinishing = useState(false);

    Future<void> advance(String? answer) async {
      if (isFinishing.value) return;

      final provider = context.read<QuizProvider>();
      provider.answerCurrentQuestion(answer);
      selectedAnswer.value = '';

      if (provider.quizInfo.currentQuestion >=
          provider.quiz!.questions.length) {
        isFinishing.value = true;
        provider.quizInfo.time?.stop();
        await provider.uploadQuizToDatabase();

        if (context.mounted) {
          await context.replaceRoute(const QuizEndRoute());
        }
      }
    }

    final currentQuestion =
        quizProvider.quiz!.questions[quizProvider.quizInfo.currentQuestion];

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Container(
            width: calculateMaxWidth(context),
            padding: const EdgeInsets.symmetric(horizontal: kLargePadding),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(kLargePadding),
                  child: Text(
                    "${quizProvider.quizInfo.name} Quiz",
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    InfoBox(
                      child: Text(
                        "${quizProvider.quizInfo.currentQuestion + 1} / ${quizProvider.quiz?.questions.length}",
                      ),
                    ),
                    InfoBox(
                      child: Text(currentQuestion.difficulty.name),
                    ),
                    InfoBox(
                      child: Text(
                        "Answered: ${quizProvider.quizInfo.currentQuestion}",
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: kHugePadding),
                  child: Text(
                    currentQuestion.question,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
                ...currentQuestion.answers!.map(
                  (answer) => Padding(
                    padding: const EdgeInsets.only(bottom: kDefaultPadding),
                    child: AnswerContainer(
                      answer: answer,
                      selectedAnswer: selectedAnswer.value,
                      setSelectedAnswer: () {
                        selectedAnswer.value = answer;
                      },
                    ),
                  ),
                ),
                const Spacer(),
                CustomElevatedButton(
                  onPressed: () async {
                    if (selectedAnswer.value.isEmpty) return;
                    await advance(selectedAnswer.value.substring(4));
                  },
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        isFinishing.value ? "Submitting..." : "Next",
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: kDefaultPadding),
                CustomElevatedButton(
                  onPressed: () => advance(null),
                  color: Colors.white,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text("Skip",
                          style: Theme.of(context).textTheme.bodyLarge),
                    ],
                  ),
                ),
                const SizedBox(height: kLargeSpacing),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
