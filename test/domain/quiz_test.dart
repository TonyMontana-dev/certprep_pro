import 'dart:math';

import 'package:certprep_pro/src/domain/quiz.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fixtures.dart';

void main() {
  final questions = [
    question('q1', correct: 'a'),
    question('q2', correct: 'b'),
    question('q3', correct: 'c'),
  ];

  test('rejects an empty question list', () {
    expect(
      () => QuizState.start(const [], random: Random(1)),
      throwsArgumentError,
    );
  });

  test('keeps every question and option, shuffled', () {
    final quiz = QuizState.start(questions, random: Random(7));

    expect(quiz.length, 3);
    expect(quiz.items.map((i) => i.question.id).toSet(), {'q1', 'q2', 'q3'});
    for (final item in quiz.items) {
      expect(item.options.map((o) => o.id).toSet(), {'a', 'b', 'c', 'd'});
    }
  });

  test('shuffles option order across questions', () {
    // With 4 options, the chance that 50 questions all keep the authored
    // order is (1/24)^50, so this cannot pass by accident.
    final many = [for (var i = 0; i < 50; i++) question('q$i')];
    final quiz = QuizState.start(many, random: Random(3));
    final unchanged = quiz.items.where(
      (i) => i.options.map((o) => o.id).join() == 'abcd',
    );
    expect(unchanged.length, lessThan(many.length));
  });

  test('keeps question order when asked', () {
    final quiz = QuizState.start(
      questions,
      random: Random(1),
      shuffleQuestions: false,
    );
    expect(quiz.items.map((i) => i.question.id), ['q1', 'q2', 'q3']);
  });

  test('scores first answers and blocks a second answer', () {
    var quiz = QuizState.start(
      questions,
      random: Random(1),
      shuffleQuestions: false,
    );
    expect(quiz.isCurrentAnswered, isFalse);
    expect(quiz.isCurrentCorrect, isNull);

    quiz = quiz.answer('a'); // q1 correct
    expect(quiz.isCurrentCorrect, isTrue);
    expect(() => quiz.answer('b'), throwsStateError);

    quiz = quiz.next().answer('a'); // q2 wrong
    expect(quiz.isCurrentCorrect, isFalse);

    quiz = quiz.next().answer('c'); // q3 correct
    expect(quiz.isLast, isTrue);
    expect(quiz.answeredCount, 3);
    expect(quiz.correctCount, 2);
  });

  test('refuses to skip ahead, run past the end or take unknown options', () {
    final quiz = QuizState.start(questions, random: Random(1));
    expect(quiz.next, throwsStateError);
    expect(() => quiz.answer('z'), throwsArgumentError);

    var done = quiz;
    for (var i = 0; i < quiz.length; i++) {
      done = done.answer('a');
      if (!done.isLast) done = done.next();
    }
    expect(done.next, throwsStateError);
  });

  test('transitions never change the previous state', () {
    final start = QuizState.start(questions, random: Random(1));
    final answered = start.answer('a');
    expect(start.isCurrentAnswered, isFalse);
    expect(answered.isCurrentAnswered, isTrue);
  });
}
