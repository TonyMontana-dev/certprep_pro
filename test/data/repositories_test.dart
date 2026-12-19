import 'dart:math';

import 'package:certprep_pro/src/data/content/bank_sync.dart';
import 'package:certprep_pro/src/data/db/app_database.dart';
import 'package:certprep_pro/src/data/repositories/drift_repositories.dart';
import 'package:certprep_pro/src/domain/progress.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fixtures.dart';

void main() {
  late AppDatabase db;

  setUp(() async {
    db = memoryDatabase();
    await BankSync(db).syncBundled([
      bankFile(bankJson()),
      bankFile(
        bankJson(
          courseId: 'alpha',
          courseTitle: 'Alpha Course',
          topics: {
            'alpha.one': [questionJson('alpha-0001')],
          },
        ),
        name: 'alpha.json',
      ),
    ]);
  });
  tearDown(() => db.close());

  group('catalog', () {
    test('lists tracks with courses sorted by title', () async {
      final tracks = await DriftCatalogRepository(db).tracksWithCourses();
      expect(tracks.single.track.title, 'Certifications');
      expect(tracks.single.courses.map((c) => c.title), [
        'Alpha Course',
        'Demo Course',
      ]);
    });

    test('lists topics in authored order with question counts', () async {
      final topics = await DriftCatalogRepository(db).topicsWithCounts('demo');
      expect(
        [for (final t in topics) (t.topic.id, t.questionCount)],
        [('demo.basics', 2), ('demo.advanced', 1)],
      );
    });
  });

  group('questions', () {
    test('loads a course or a topic in authored order, with options', () async {
      final repo = DriftQuestionRepository(db);
      final course = await repo.questions((courseId: 'demo', topicId: null));
      expect(course.map((q) => q.id), ['demo-0001', 'demo-0002', 'demo-0003']);
      expect(course[1].options.map((o) => o.id), ['a', 'b', 'c', 'd']);
      expect(course[1].correctOption.id, 'c');

      final topic = await repo.questions((
        courseId: 'demo',
        topicId: 'demo.advanced',
      ));
      expect(topic.map((q) => q.id), ['demo-0003']);
    });

    test('picks distinct random questions within the scope', () async {
      final repo = DriftQuestionRepository(db);
      final picked = await repo.randomQuestions(
        (courseId: 'demo', topicId: null),
        count: 10,
        random: Random(1),
      );
      expect(picked, hasLength(3));
      expect(picked.map((q) => q.id).toSet(), hasLength(3));
      expect(picked.every((q) => q.id.startsWith('demo-')), isTrue);
      expect(picked.every((q) => q.options.length == 4), isTrue);
    });

    test('random picks honour the count and are reproducible', () async {
      final repo = DriftQuestionRepository(db);
      Future<List<String>> pick(int seed) async => [
        for (final q in await repo.randomQuestions(
          (courseId: 'demo', topicId: null),
          count: 2,
          random: Random(seed),
        ))
          q.id,
      ];
      final first = await pick(5);
      expect(first, hasLength(2));
      expect(await pick(5), first);
    });
  });

  group('progress', () {
    test('counts every answer, including several in one topic', () async {
      // Regression: the old code lost all but one answer per domain per quiz.
      final repo = DriftProgressRepository(db);
      final session = await repo.startSession(
        mode: StudyMode.practice,
        scope: (courseId: 'demo', topicId: null),
        plannedQuestions: 3,
        startedAt: DateTime.utc(2026, 1, 1, 9),
      );
      for (final (id, correct, seconds) in [
        ('demo-0001', true, 4),
        ('demo-0002', false, 6),
        ('demo-0003', true, 10),
      ]) {
        await repo.recordAnswer(
          sessionId: session,
          questionId: id,
          selectedOptionId: 'a',
          isCorrect: correct,
          answeredAt: DateTime.utc(2026, 1, 1, 9),
          responseTime: Duration(seconds: seconds),
        );
      }
      await repo.finishSession(
        session,
        finishedAt: DateTime.utc(2026, 1, 1, 9, 5),
      );

      final summary = (await repo.sessionSummary(session))!;
      expect(summary.mode, StudyMode.practice);
      expect(summary.answered, 3);
      expect(summary.correct, 2);
      expect(summary.totalResponseTime, const Duration(seconds: 20));
      expect(summary.finishedAt, DateTime.utc(2026, 1, 1, 9, 5));

      final stats = await repo.watchTopicStats().first;
      expect(
        [for (final s in stats) (s.topicId, s.answered, s.correct)],
        [('demo.basics', 2, 1), ('demo.advanced', 1, 1)],
      );
      expect(stats.first.totalResponseTime, const Duration(seconds: 10));
      expect(StatsTotals.of(stats).accuracy, closeTo(2 / 3, 1e-9));
    });

    test('returns null for an unknown session', () async {
      expect(await DriftProgressRepository(db).sessionSummary(99), isNull);
    });
  });

  group('bookmarks', () {
    test('adding twice keeps one, newest first, removable', () async {
      final repo = DriftBookmarkRepository(db);
      await repo.add('demo-0002', at: DateTime.utc(2026, 1, 1));
      await repo.add('demo-0001', at: DateTime.utc(2026, 1, 2));
      await repo.add('demo-0001', at: DateTime.utc(2026, 1, 3));

      final saved = await repo.watchBookmarkedQuestions().first;
      expect(saved.map((q) => q.id), ['demo-0001', 'demo-0002']);
      expect(saved.first.options, hasLength(4));

      await repo.remove('demo-0001');
      expect(await repo.watchBookmarkedIds().first, {'demo-0002'});
    });
  });

  test('settings round-trip and overwrite', () async {
    final repo = DriftSettingsRepository(db);
    expect(await repo.read('theme'), isNull);
    await repo.write('theme', 'dark');
    await repo.write('theme', 'light');
    expect(await repo.read('theme'), 'light');
  });
}
