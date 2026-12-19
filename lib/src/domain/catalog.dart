/// Study content: tracks contain courses or certifications, courses contain
/// topics, topics contain questions.
///
/// Pure Dart: no Flutter or database imports, so this layer is unit-testable
/// in isolation.
library;

/// A group of courses, e.g. "Certifications" or a degree programme.
final class Track {
  const Track({required this.id, required this.title});

  final String id;
  final String title;
}

/// A course or certification, e.g. ISC2 CC.
final class Course {
  const Course({required this.id, required this.trackId, required this.title});

  final String id;
  final String trackId;
  final String title;
}

/// A topic (exam domain or course unit) inside a course.
final class Topic {
  const Topic({required this.id, required this.courseId, required this.title});

  final String id;
  final String courseId;
  final String title;
}

/// One answer option of a question.
final class AnswerOption {
  const AnswerOption({
    required this.id,
    required this.text,
    required this.isCorrect,
    this.explanation,
  });

  /// Stable within its question, e.g. `a`.
  final String id;
  final String text;
  final bool isCorrect;

  /// Optional explanation of why this option is right or wrong.
  final String? explanation;
}

/// A single-answer multiple-choice question.
///
/// Banks are validated on import, so every question has exactly one correct
/// option.
final class Question {
  Question({
    required this.id,
    required this.topicId,
    required this.stem,
    required List<AnswerOption> options,
    this.explanation,
    this.isDraft = false,
  }) : options = List.unmodifiable(options);

  final String id;
  final String topicId;
  final String stem;

  /// Options in authored order. Shuffle a copy for display.
  final List<AnswerOption> options;
  final String? explanation;

  /// Written but not yet reviewed by a person; the app labels it as a draft.
  final bool isDraft;

  AnswerOption get correctOption => options.firstWhere((o) => o.isCorrect);

  AnswerOption? optionById(String optionId) {
    for (final option in options) {
      if (option.id == optionId) return option;
    }
    return null;
  }
}

/// A track with its courses, for pickers.
typedef TrackWithCourses = ({Track track, List<Course> courses});

/// A topic with the number of questions it holds, for pickers.
typedef TopicWithCount = ({Topic topic, int questionCount});

/// What to study: a whole course, or one topic in it.
///
/// A record, so two scopes with the same values are equal.
typedef StudyScope = ({String courseId, String? topicId});
