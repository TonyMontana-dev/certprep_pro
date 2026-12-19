import 'dart:math';

import 'package:drift/drift.dart';

import '../../domain/catalog.dart';
import '../../domain/progress.dart';
import '../../domain/repositories.dart';
import '../db/app_database.dart';

final class DriftCatalogRepository implements CatalogRepository {
  DriftCatalogRepository(this._db);

  final AppDatabase _db;

  @override
  Future<List<TrackWithCourses>> tracksWithCourses() async {
    final tracks = await (_db.select(
      _db.tracks,
    )..orderBy([(t) => OrderingTerm.asc(t.title)])).get();
    final courses = await (_db.select(
      _db.courses,
    )..orderBy([(c) => OrderingTerm.asc(c.title)])).get();
    return [
      for (final t in tracks)
        (
          track: Track(id: t.id, title: t.title),
          courses: [
            for (final c in courses)
              if (c.trackId == t.id) _course(c),
          ],
        ),
    ].where((t) => t.courses.isNotEmpty).toList();
  }

  @override
  Future<Course?> course(String courseId) async {
    final row = await (_db.select(
      _db.courses,
    )..where((c) => c.id.equals(courseId))).getSingleOrNull();
    return row == null ? null : _course(row);
  }

  @override
  Future<Topic?> topic(String topicId) async {
    final row = await (_db.select(
      _db.topics,
    )..where((t) => t.id.equals(topicId))).getSingleOrNull();
    return row == null
        ? null
        : Topic(id: row.id, courseId: row.courseId, title: row.title);
  }

  @override
  Future<List<TopicWithCount>> topicsWithCounts(String courseId) async {
    final count = _db.questions.id.count();
    final query =
        _db.select(_db.topics).join([
            leftOuterJoin(
              _db.questions,
              _db.questions.topicId.equalsExp(_db.topics.id),
            ),
          ])
          ..addColumns([count])
          ..where(_db.topics.courseId.equals(courseId))
          ..groupBy([_db.topics.id])
          ..orderBy([OrderingTerm.asc(_db.topics.position)]);
    final rows = await query.get();
    return [
      for (final row in rows)
        (
          topic: _topic(row.readTable(_db.topics)),
          questionCount: row.read(count) ?? 0,
        ),
    ];
  }

  Course _course(CourseRow c) =>
      Course(id: c.id, trackId: c.trackId, title: c.title);

  Topic _topic(TopicRow t) =>
      Topic(id: t.id, courseId: t.courseId, title: t.title);
}

final class DriftQuestionRepository implements QuestionRepository {
  DriftQuestionRepository(this._db);

  final AppDatabase _db;

  @override
  Future<List<Question>> questions(StudyScope scope) async {
    final query =
        _db.select(_db.questions).join([
            innerJoin(
              _db.topics,
              _db.topics.id.equalsExp(_db.questions.topicId),
            ),
          ])
          ..where(_scopeFilter(scope))
          ..orderBy([
            OrderingTerm.asc(_db.topics.position),
            OrderingTerm.asc(_db.questions.position),
          ]);
    final rows = [
      for (final r in await query.get()) r.readTable(_db.questions),
    ];
    return _withOptions(rows);
  }

  @override
  Future<List<Question>> randomQuestions(
    StudyScope scope, {
    required int count,
    required Random random,
  }) async {
    if (count <= 0) return const [];
    // Shuffle only the ids, then load the picked questions. Using [random]
    // rather than SQLite's random() keeps all randomness injectable.
    final query =
        _db.selectOnly(_db.questions).join([
            innerJoin(
              _db.topics,
              _db.topics.id.equalsExp(_db.questions.topicId),
            ),
          ])
          ..addColumns([_db.questions.id])
          ..where(_scopeFilter(scope))
          ..orderBy([OrderingTerm.asc(_db.questions.id)]);
    final ids = [for (final r in await query.get()) r.read(_db.questions.id)!]
      ..shuffle(random);
    final picked = ids.take(count).toList();
    if (picked.isEmpty) return const [];
    final rows = await (_db.select(
      _db.questions,
    )..where((q) => q.id.isIn(picked))).get();
    final byId = {for (final r in rows) r.id: r};
    return _withOptions([for (final id in picked) byId[id]!]);
  }

  Expression<bool> _scopeFilter(StudyScope scope) {
    final inCourse = _db.topics.courseId.equals(scope.courseId);
    final topicId = scope.topicId;
    return topicId == null
        ? inCourse
        : inCourse & _db.questions.topicId.equals(topicId);
  }

  /// Loads the options of [rows] in one query (no query per question).
  Future<List<Question>> _withOptions(List<QuestionRow> rows) =>
      loadQuestions(_db, rows);
}

/// Turns question rows into [Question]s, loading all their options at once.
Future<List<Question>> loadQuestions(
  AppDatabase db,
  List<QuestionRow> rows,
) async {
  if (rows.isEmpty) return const [];
  final options = <String, List<AnswerOption>>{};
  // SQLite limits bound variables per statement; stay well below it.
  const chunk = 500;
  for (var i = 0; i < rows.length; i += chunk) {
    final ids = [for (final r in rows.skip(i).take(chunk)) r.id];
    final optionRows =
        await (db.select(db.questionOptions)
              ..where((o) => o.questionId.isIn(ids))
              ..orderBy([(o) => OrderingTerm.asc(o.position)]))
            .get();
    for (final o in optionRows) {
      options
          .putIfAbsent(o.questionId, () => [])
          .add(
            AnswerOption(
              id: o.optionId,
              text: o.body,
              isCorrect: o.isCorrect,
              explanation: o.explanation,
            ),
          );
    }
  }
  return [
    for (final r in rows)
      Question(
        id: r.id,
        topicId: r.topicId,
        stem: r.stem,
        explanation: r.explanation,
        options: options[r.id] ?? const [],
        isDraft: r.isDraft,
      ),
  ];
}

final class DriftProgressRepository implements ProgressRepository {
  DriftProgressRepository(this._db);

  final AppDatabase _db;

  @override
  Future<int> startSession({
    required StudyMode mode,
    required StudyScope scope,
    required int plannedQuestions,
    required DateTime startedAt,
  }) {
    return _db
        .into(_db.studySessions)
        .insert(
          StudySessionsCompanion.insert(
            mode: mode.name,
            courseId: scope.courseId,
            topicId: Value(scope.topicId),
            plannedQuestions: plannedQuestions,
            startedAt: startedAt,
          ),
        );
  }

  @override
  Future<void> recordAnswer({
    required int sessionId,
    required String questionId,
    required String selectedOptionId,
    required bool isCorrect,
    required DateTime answeredAt,
    required Duration responseTime,
  }) async {
    await _db
        .into(_db.answerEvents)
        .insert(
          AnswerEventsCompanion.insert(
            sessionId: sessionId,
            questionId: questionId,
            selectedOptionId: selectedOptionId,
            isCorrect: isCorrect,
            answeredAt: answeredAt,
            responseMs: responseTime.inMilliseconds,
          ),
        );
  }

  @override
  Future<void> finishSession(
    int sessionId, {
    required DateTime finishedAt,
  }) async {
    await (_db.update(_db.studySessions)..where((s) => s.id.equals(sessionId)))
        .write(StudySessionsCompanion(finishedAt: Value(finishedAt)));
  }

  @override
  Future<SessionSummary?> sessionSummary(int sessionId) async {
    final session = await (_db.select(
      _db.studySessions,
    )..where((s) => s.id.equals(sessionId))).getSingleOrNull();
    if (session == null) return null;

    final answered = _db.answerEvents.id.count();
    final correct = _db.answerEvents.isCorrect.cast<int>().sum();
    final totalMs = _db.answerEvents.responseMs.sum();
    final totals =
        await (_db.selectOnly(_db.answerEvents)
              ..addColumns([answered, correct, totalMs])
              ..where(_db.answerEvents.sessionId.equals(sessionId)))
            .getSingle();

    return SessionSummary(
      id: session.id,
      mode: StudyMode.values.byName(session.mode),
      courseId: session.courseId,
      topicId: session.topicId,
      plannedQuestions: session.plannedQuestions,
      answered: totals.read(answered) ?? 0,
      correct: totals.read(correct) ?? 0,
      totalResponseTime: Duration(milliseconds: totals.read(totalMs) ?? 0),
      startedAt: session.startedAt,
      finishedAt: session.finishedAt,
    );
  }

  @override
  Stream<List<TopicStats>> watchTopicStats() {
    final answered = _db.answerEvents.id.count();
    final correct = _db.answerEvents.isCorrect.cast<int>().sum();
    final totalMs = _db.answerEvents.responseMs.sum();
    final query =
        _db.selectOnly(_db.answerEvents).join([
            innerJoin(
              _db.questions,
              _db.questions.id.equalsExp(_db.answerEvents.questionId),
            ),
            innerJoin(
              _db.topics,
              _db.topics.id.equalsExp(_db.questions.topicId),
            ),
            innerJoin(
              _db.courses,
              _db.courses.id.equalsExp(_db.topics.courseId),
            ),
          ])
          ..addColumns([
            _db.courses.id,
            _db.courses.title,
            _db.topics.id,
            _db.topics.title,
            answered,
            correct,
            totalMs,
          ])
          ..groupBy([_db.topics.id])
          ..orderBy([
            OrderingTerm.asc(_db.courses.title),
            OrderingTerm.asc(_db.topics.position),
          ]);
    return query.watch().map(
      (rows) => [
        for (final r in rows)
          TopicStats(
            courseId: r.read(_db.courses.id)!,
            courseTitle: r.read(_db.courses.title)!,
            topicId: r.read(_db.topics.id)!,
            topicTitle: r.read(_db.topics.title)!,
            answered: r.read(answered) ?? 0,
            correct: r.read(correct) ?? 0,
            totalResponseTime: Duration(milliseconds: r.read(totalMs) ?? 0),
          ),
      ],
    );
  }
}

final class DriftBookmarkRepository implements BookmarkRepository {
  DriftBookmarkRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<Set<String>> watchBookmarkedIds() {
    return _db
        .select(_db.bookmarks)
        .watch()
        .map((rows) => {for (final r in rows) r.questionId});
  }

  @override
  Stream<List<Question>> watchBookmarkedQuestions() {
    final query = _db.select(_db.questions).join([
      innerJoin(
        _db.bookmarks,
        _db.bookmarks.questionId.equalsExp(_db.questions.id),
      ),
    ])..orderBy([OrderingTerm.desc(_db.bookmarks.createdAt)]);
    return query.watch().asyncMap(
      (rows) => loadQuestions(_db, [
        for (final r in rows) r.readTable(_db.questions),
      ]),
    );
  }

  @override
  Future<void> add(String questionId, {required DateTime at}) async {
    await _db
        .into(_db.bookmarks)
        .insert(
          BookmarksCompanion.insert(questionId: questionId, createdAt: at),
          mode: InsertMode.insertOrIgnore,
        );
  }

  @override
  Future<void> remove(String questionId) async {
    await (_db.delete(
      _db.bookmarks,
    )..where((b) => b.questionId.equals(questionId))).go();
  }
}

final class DriftSettingsRepository implements SettingsRepository {
  DriftSettingsRepository(this._db);

  final AppDatabase _db;

  @override
  Future<String?> read(String key) async {
    final row = await (_db.select(
      _db.appSettings,
    )..where((s) => s.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  @override
  Future<void> write(String key, String value) async {
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: key, value: value),
        );
  }
}
