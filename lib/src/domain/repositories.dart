import 'dart:math';

import 'catalog.dart';
import 'progress.dart';

/// Read access to tracks, courses and topics.
abstract interface class CatalogRepository {
  Future<List<TrackWithCourses>> tracksWithCourses();

  Future<Course?> course(String courseId);

  Future<Topic?> topic(String topicId);

  /// Topics of [courseId] in authored order, with their question counts.
  Future<List<TopicWithCount>> topicsWithCounts(String courseId);
}

/// Read access to questions.
abstract interface class QuestionRepository {
  /// All questions in [scope], in authored order.
  Future<List<Question>> questions(StudyScope scope);

  /// Up to [count] distinct questions picked from [scope] using [random].
  Future<List<Question>> randomQuestions(
    StudyScope scope, {
    required int count,
    required Random random,
  });
}

/// Study sessions and answer history.
abstract interface class ProgressRepository {
  /// Creates a session and returns its id.
  Future<int> startSession({
    required StudyMode mode,
    required StudyScope scope,
    required int plannedQuestions,
    required DateTime startedAt,
  });

  /// Stores one answer immediately, so progress survives the app closing.
  Future<void> recordAnswer({
    required int sessionId,
    required String questionId,
    required String selectedOptionId,
    required bool isCorrect,
    required DateTime answeredAt,
    required Duration responseTime,
  });

  Future<void> finishSession(int sessionId, {required DateTime finishedAt});

  Future<SessionSummary?> sessionSummary(int sessionId);

  /// Per-topic statistics, updated as answers are recorded.
  Stream<List<TopicStats>> watchTopicStats();
}

/// Questions the user saved for later.
abstract interface class BookmarkRepository {
  Stream<Set<String>> watchBookmarkedIds();

  /// Bookmarked questions, newest first.
  Stream<List<Question>> watchBookmarkedQuestions();

  /// Adds a bookmark. Adding one that exists is a no-op.
  Future<void> add(String questionId, {required DateTime at});

  Future<void> remove(String questionId);
}

/// Small key-value app settings.
abstract interface class SettingsRepository {
  Future<String?> read(String key);

  Future<void> write(String key, String value);
}
