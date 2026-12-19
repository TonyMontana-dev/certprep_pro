import 'dart:math';

import 'catalog.dart';

/// A question as shown in a quiz, with its options in display order.
final class QuizItem {
  QuizItem(this.question, List<AnswerOption> options)
    : options = List.unmodifiable(options);

  final Question question;
  final List<AnswerOption> options;
}

/// Immutable state of a quiz: which question is shown and what was answered.
///
/// Only the first answer to each question counts. Every transition returns a
/// new state and throws on invalid input, so the UI cannot record an answer
/// twice or skip an unanswered question.
final class QuizState {
  QuizState._(this.items, this.index, Map<String, String> selections)
    : _selections = Map.unmodifiable(selections);

  /// Starts a quiz over [questions]. Option order is always shuffled so the
  /// correct answer's position gives nothing away; question order is shuffled
  /// unless [shuffleQuestions] is false.
  factory QuizState.start(
    List<Question> questions, {
    required Random random,
    bool shuffleQuestions = true,
  }) {
    if (questions.isEmpty) {
      throw ArgumentError.value(questions, 'questions', 'must not be empty');
    }
    final ordered = [...questions];
    if (shuffleQuestions) ordered.shuffle(random);
    final items = [
      for (final q in ordered) QuizItem(q, [...q.options]..shuffle(random)),
    ];
    return QuizState._(List.unmodifiable(items), 0, const {});
  }

  final List<QuizItem> items;
  final int index;

  /// Question id → selected option id.
  final Map<String, String> _selections;

  QuizItem get current => items[index];
  int get length => items.length;
  bool get isLast => index == items.length - 1;

  String? get selectedOptionId => _selections[current.question.id];
  bool get isCurrentAnswered => selectedOptionId != null;

  /// Whether the current answer is correct, or `null` if unanswered.
  bool? get isCurrentCorrect {
    final selected = selectedOptionId;
    if (selected == null) return null;
    return current.question.optionById(selected)!.isCorrect;
  }

  int get answeredCount => _selections.length;

  int get correctCount {
    var count = 0;
    for (final item in items) {
      final selected = _selections[item.question.id];
      if (selected != null && item.question.optionById(selected)!.isCorrect) {
        count++;
      }
    }
    return count;
  }

  /// Records [optionId] as the answer to the current question.
  QuizState answer(String optionId) {
    if (isCurrentAnswered) {
      throw StateError('Question ${current.question.id} is already answered.');
    }
    if (current.question.optionById(optionId) == null) {
      throw ArgumentError.value(optionId, 'optionId', 'not an option');
    }
    return QuizState._(items, index, {
      ..._selections,
      current.question.id: optionId,
    });
  }

  /// Moves to the next question. The current one must be answered first.
  QuizState next() {
    if (!isCurrentAnswered) {
      throw StateError('Answer the current question before moving on.');
    }
    if (isLast) throw StateError('Already at the last question.');
    return QuizState._(items, index + 1, _selections);
  }
}
