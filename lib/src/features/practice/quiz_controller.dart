import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../domain/catalog.dart';
import '../../domain/progress.dart';
import '../../domain/quiz.dart';

/// Number of questions in a quick quiz.
const int quickQuizLength = 10;

/// What to quiz on and how. A record, so equal requests share one provider.
typedef QuizRequest = ({StudyScope scope, StudyMode mode});

/// Thrown when a scope has no questions to quiz on.
final class NoQuestionsException implements Exception {
  const NoQuestionsException();

  @override
  String toString() => 'There are no questions here yet.';
}

/// A running quiz and the session it is recorded under.
final class QuizViewState {
  const QuizViewState({
    required this.quiz,
    required this.sessionId,
    required this.shownAt,
  });

  final QuizState quiz;
  final int sessionId;

  /// When the current question appeared, for timing the answer.
  final DateTime shownAt;

  QuizViewState copyWith({QuizState? quiz, DateTime? shownAt}) => QuizViewState(
    quiz: quiz ?? this.quiz,
    sessionId: sessionId,
    shownAt: shownAt ?? this.shownAt,
  );
}

/// Disposed when the quiz screen closes, so every visit starts a new session.
final quizControllerProvider = AsyncNotifierProvider.autoDispose
    .family<QuizController, QuizViewState, QuizRequest>(QuizController.new);

final class QuizController extends AsyncNotifier<QuizViewState> {
  QuizController(this.request);

  final QuizRequest request;

  @override
  Future<QuizViewState> build() async {
    final questions = ref.read(questionRepositoryProvider);
    final random = ref.read(randomProvider);
    final (:scope, :mode) = request;
    final picked = switch (mode) {
      StudyMode.practice => await questions.questions(scope),
      StudyMode.quick => await questions.randomQuestions(
        scope,
        count: quickQuizLength,
        random: random,
      ),
    };
    if (picked.isEmpty) throw const NoQuestionsException();

    final quiz = QuizState.start(picked, random: random);
    final now = ref.read(clockProvider)();
    final sessionId = await ref
        .read(progressRepositoryProvider)
        .startSession(
          mode: mode,
          scope: scope,
          plannedQuestions: quiz.length,
          startedAt: now,
        );
    return QuizViewState(quiz: quiz, sessionId: sessionId, shownAt: now);
  }

  /// Records [optionId] as the answer to the current question. The screen
  /// updates at once; the answer is then saved, and a missed question is
  /// bookmarked for review.
  Future<void> answer(String optionId) async {
    final current = state.value;
    if (current == null || current.quiz.isCurrentAnswered) return;

    final now = ref.read(clockProvider)();
    final quiz = current.quiz.answer(optionId);
    state = AsyncData(current.copyWith(quiz: quiz));

    final question = current.quiz.current.question;
    final correct = quiz.isCurrentCorrect!;
    await ref
        .read(progressRepositoryProvider)
        .recordAnswer(
          sessionId: current.sessionId,
          questionId: question.id,
          selectedOptionId: optionId,
          isCorrect: correct,
          answeredAt: now,
          responseTime: now.difference(current.shownAt),
        );
    if (!correct) {
      await ref.read(bookmarkRepositoryProvider).add(question.id, at: now);
    }
  }

  void next() {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        quiz: current.quiz.next(),
        shownAt: ref.read(clockProvider)(),
      ),
    );
  }

  /// Marks the session finished and returns its id.
  Future<int> finish() async {
    final current = state.requireValue;
    await ref
        .read(progressRepositoryProvider)
        .finishSession(
          current.sessionId,
          finishedAt: ref.read(clockProvider)(),
        );
    return current.sessionId;
  }
}
