import 'package:certprep_pro/src/domain/banks.dart';
import 'package:certprep_pro/src/data/content/bank_sync.dart';
import 'package:certprep_pro/src/data/db/app_database.dart';
import 'package:certprep_pro/src/data/repositories/drift_repositories.dart';
import 'package:certprep_pro/src/domain/progress.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fixtures.dart';

void main() {
  late AppDatabase db;
  late BankSync sync;

  setUp(() {
    db = memoryDatabase();
    sync = BankSync(db, clock: () => DateTime.utc(2026, 1, 1));
  });
  tearDown(() => db.close());

  Future<List<String>> questionIds() async =>
      [for (final q in await db.select(db.questions).get()) q.id]..sort();

  test('imports a bank, then skips it while unchanged', () async {
    expect(await sync.syncBundled([bankFile(bankJson())]), {
      'demo': BankSyncOutcome.imported,
    });
    expect(await questionIds(), ['demo-0001', 'demo-0002', 'demo-0003']);
    expect(await db.select(db.questionOptions).get(), hasLength(12));

    expect(await sync.syncBundled([bankFile(bankJson())]), {
      'demo': BankSyncOutcome.unchanged,
    });
  });

  test('updates in place and keeps bookmarks and history', () async {
    await sync.syncBundled([bankFile(bankJson())]);
    final progress = DriftProgressRepository(db);
    final bookmarks = DriftBookmarkRepository(db);
    final session = await progress.startSession(
      mode: StudyMode.practice,
      scope: (courseId: 'demo', topicId: null),
      plannedQuestions: 3,
      startedAt: DateTime.utc(2026, 1, 2),
    );
    await progress.recordAnswer(
      sessionId: session,
      questionId: 'demo-0001',
      selectedOptionId: 'a',
      isCorrect: true,
      answeredAt: DateTime.utc(2026, 1, 2),
      responseTime: const Duration(seconds: 3),
    );
    await bookmarks.add('demo-0001', at: DateTime.utc(2026, 1, 2));

    // New version: reworded stem for 0001, 0003 removed, 0004 added.
    final v2 = bankJson(
      topics: {
        'demo.basics': [
          questionJson('demo-0001', stem: 'Reworded?'),
          questionJson('demo-0002', correct: 'c'),
          questionJson('demo-0004'),
        ],
      },
    );
    expect(await sync.syncBundled([bankFile(v2)]), {
      'demo': BankSyncOutcome.updated,
    });

    expect(await questionIds(), ['demo-0001', 'demo-0002', 'demo-0004']);
    final topics = await db.select(db.topics).get();
    expect(topics.map((t) => t.id), ['demo.basics']);
    final q1 = await (db.select(
      db.questions,
    )..where((q) => q.id.equals('demo-0001'))).getSingle();
    expect(q1.stem, 'Reworded?');

    expect(await bookmarks.watchBookmarkedIds().first, {'demo-0001'});
    final stats = await progress.watchTopicStats().first;
    expect(stats.single.answered, 1);
  });

  test('a question moved to another topic keeps its history', () async {
    await sync.syncBundled([bankFile(bankJson())]);
    final progress = DriftProgressRepository(db);
    final session = await progress.startSession(
      mode: StudyMode.practice,
      scope: (courseId: 'demo', topicId: null),
      plannedQuestions: 1,
      startedAt: DateTime.utc(2026, 1, 2),
    );
    await progress.recordAnswer(
      sessionId: session,
      questionId: 'demo-0001',
      selectedOptionId: 'a',
      isCorrect: true,
      answeredAt: DateTime.utc(2026, 1, 2),
      responseTime: const Duration(seconds: 1),
    );
    await DriftBookmarkRepository(db).add('demo-0001', at: DateTime.utc(2026));

    // demo-0001 moves to a brand-new topic; the old topics disappear.
    await sync.syncBundled([
      bankFile(
        bankJson(
          topics: {
            'demo.renamed': [questionJson('demo-0001')],
          },
        ),
      ),
    ]);
    final stats = await progress.watchTopicStats().first;
    expect(stats.single.topicId, 'demo.renamed');
    expect(stats.single.answered, 1);
    expect(await DriftBookmarkRepository(db).watchBookmarkedIds().first, {
      'demo-0001',
    });
  });

  test('removes options a new version dropped', () async {
    await sync.syncBundled([bankFile(bankJson())]);
    final v2 = bankJson(
      topics: {
        'demo.basics': [
          questionJson('demo-0001')
            ..['options'] = [
              {'id': 'a', 'text': 'A', 'correct': true},
              {'id': 'b', 'text': 'B', 'correct': false},
            ],
        ],
      },
    );
    await sync.syncBundled([bankFile(v2)]);
    final options = await db.select(db.questionOptions).get();
    expect(options.map((o) => '${o.questionId}/${o.optionId}'), [
      'demo-0001/a',
      'demo-0001/b',
    ]);
  });

  test('validates every file before writing anything', () async {
    final broken = bankJson(courseId: 'other')..['formatVersion'] = 3;
    await expectLater(
      sync.syncBundled([
        bankFile(bankJson()),
        bankFile(broken, name: 'other.json'),
      ]),
      throwsA(isA<BankFormatException>()),
    );
    expect(await db.select(db.courses).get(), isEmpty);
  });

  test('rejects two files for the same course', () async {
    await expectLater(
      sync.syncBundled([
        bankFile(bankJson(), name: 'a.json'),
        bankFile(bankJson(), name: 'b.json'),
      ]),
      throwsA(
        isA<BankConflictException>().having(
          (e) => e.message,
          'message',
          contains('"a.json" and "b.json"'),
        ),
      ),
    );
  });

  test('rejects one track id with two titles', () async {
    await expectLater(
      sync.syncBundled([
        bankFile(bankJson(), name: 'a.json'),
        bankFile(
          bankJson(courseId: 'other', trackTitle: 'Certs'),
          name: 'b.json',
        ),
      ]),
      throwsA(isA<BankConflictException>()),
    );
  });
}
