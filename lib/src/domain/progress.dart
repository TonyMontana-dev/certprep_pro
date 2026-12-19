/// Study history and statistics.
library;

/// How a study session was run. Stored by [name]: never rename a value.
enum StudyMode {
  /// Every question in the scope, with feedback after each answer.
  practice,

  /// A short random set from the scope, with feedback after each answer.
  quick,
}

/// Accuracy as a fraction in [0, 1], or `null` when nothing was answered.
double? accuracyOf({required int correct, required int answered}) =>
    answered == 0 ? null : correct / answered;

/// Aggregated results of one session.
final class SessionSummary {
  const SessionSummary({
    required this.id,
    required this.mode,
    required this.courseId,
    required this.topicId,
    required this.plannedQuestions,
    required this.answered,
    required this.correct,
    required this.totalResponseTime,
    required this.startedAt,
    required this.finishedAt,
  });

  final int id;
  final StudyMode mode;
  final String courseId;
  final String? topicId;
  final int plannedQuestions;
  final int answered;
  final int correct;

  /// Sum of the time taken to answer each question.
  final Duration totalResponseTime;
  final DateTime startedAt;
  final DateTime? finishedAt;

  double? get accuracy => accuracyOf(correct: correct, answered: answered);
}

/// Answer statistics for one topic, across all sessions.
final class TopicStats {
  const TopicStats({
    required this.courseId,
    required this.courseTitle,
    required this.topicId,
    required this.topicTitle,
    required this.answered,
    required this.correct,
    required this.totalResponseTime,
  });

  final String courseId;
  final String courseTitle;
  final String topicId;
  final String topicTitle;
  final int answered;
  final int correct;
  final Duration totalResponseTime;

  double? get accuracy => accuracyOf(correct: correct, answered: answered);
}

/// Totals across a list of [TopicStats].
final class StatsTotals {
  StatsTotals.of(Iterable<TopicStats> stats)
    : answered = stats.fold(0, (sum, s) => sum + s.answered),
      correct = stats.fold(0, (sum, s) => sum + s.correct),
      totalResponseTime = stats.fold(
        Duration.zero,
        (sum, s) => sum + s.totalResponseTime,
      );

  final int answered;
  final int correct;
  final Duration totalResponseTime;

  double? get accuracy => accuracyOf(correct: correct, answered: answered);
}
