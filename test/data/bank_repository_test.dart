import 'dart:convert';

import 'package:certprep_pro/src/data/content/bank_sync.dart';
import 'package:certprep_pro/src/data/db/app_database.dart';
import 'package:certprep_pro/src/data/repositories/drift_bank_repository.dart';
import 'package:certprep_pro/src/data/repositories/drift_repositories.dart';
import 'package:certprep_pro/src/domain/banks.dart';
import 'package:certprep_pro/src/domain/progress.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fixtures.dart';

void main() {
  late AppDatabase db;
  late DriftBankRepository repo;
  final now = DateTime.utc(2026, 12, 19, 12);

  BankFile userBank({String stem = 'Own question?', bool draft = false}) {
    final question = questionJson('mine-0001', stem: stem);
    if (draft) question['draft'] = true;
    return (
      name: 'mine.json',
      content: jsonEncode(
        bankJson(
          courseId: 'mine',
          courseTitle: 'My Course',
          topics: {
            'mine.t': [question, questionJson('mine-0002')],
          },
        ),
      ),
    );
  }

  setUp(() async {
    db = memoryDatabase();
    repo = DriftBankRepository(db, clock: () => now);
    await BankSync(db).syncBundled([bankFile(bankJson())]);
  });
  tearDown(() => db.close());

  test('lists built-in banks', () async {
    final banks = await repo.installedBanks();
    final demo = banks.single;
    expect(demo.courseId, 'demo');
    expect(demo.origin, BankOrigin.bundled);
    expect(demo.sourceName, 'demo.json');
    expect(demo.topicCount, 2);
    expect(demo.questionCount, 3);
    expect(demo.draftCount, 0);
  });

  test('previews, imports and lists a user bank', () async {
    final preview = await repo.previewImport(userBank(draft: true));
    expect(preview.courseId, 'mine');
    expect(preview.courseTitle, 'My Course');
    expect(preview.topicCount, 1);
    expect(preview.questionCount, 2);
    expect(preview.draftCount, 1);
    expect(preview.replacesExisting, isFalse);
    expect(preview.unchanged, isFalse);
    // A preview changes nothing.
    expect(await repo.installedBanks(), hasLength(1));

    await repo.import(preview);
    final mine = (await repo.installedBanks()).firstWhere(
      (b) => b.courseId == 'mine',
    );
    expect(mine.origin, BankOrigin.imported);
    expect(mine.sourceName, 'mine.json');
    expect(mine.importedAt, now);
    expect(mine.questionCount, 2);
    expect(mine.draftCount, 1);

    final questions = await DriftQuestionRepository(db)
        .questions((courseId: 'mine', topicId: null));
    expect(questions.first.isDraft, isTrue);
    expect(questions.last.isDraft, isFalse);
  });

  test('re-importing updates in place, or reports no change', () async {
    await repo.import(await repo.previewImport(userBank()));

    final same = await repo.previewImport(userBank());
    expect(same.replacesExisting, isTrue);
    expect(same.unchanged, isTrue);

    final changed = await repo.previewImport(userBank(stem: 'Reworded?'));
    expect(changed.replacesExisting, isTrue);
    expect(changed.unchanged, isFalse);
    await repo.import(changed);
    final questions = await DriftQuestionRepository(db)
        .questions((courseId: 'mine', topicId: null));
    expect(questions.first.stem, 'Reworded?');
  });

  test('refuses to replace a built-in course', () async {
    final file = bankFile(bankJson(), name: 'copy.json');
    await expectLater(
      repo.previewImport(file),
      throwsA(
        isA<BankConflictException>().having(
          (e) => e.message,
          'message',
          contains('built into the app'),
        ),
      ),
    );
  });

  test('refuses a different title for an existing track', () async {
    final file = (
      name: 'x.json',
      content: jsonEncode(bankJson(courseId: 'x', trackTitle: 'Certs')),
    );
    await expectLater(
      repo.previewImport(file),
      throwsA(isA<BankConflictException>()),
    );
  });

  test('reports format problems without importing', () async {
    await expectLater(
      repo.previewImport((name: 'bad.json', content: '{}')),
      throwsA(isA<BankFormatException>()),
    );
    expect(await repo.installedBanks(), hasLength(1));
  });

  test('removing an imported bank deletes its content and bookmarks, '
      'and keeps answer history', () async {
    await repo.import(await repo.previewImport(userBank()));
    final progress = DriftProgressRepository(db);
    final session = await progress.startSession(
      mode: StudyMode.practice,
      scope: (courseId: 'mine', topicId: null),
      plannedQuestions: 2,
      startedAt: now,
    );
    await progress.recordAnswer(
      sessionId: session,
      questionId: 'mine-0001',
      selectedOptionId: 'a',
      isCorrect: true,
      answeredAt: now,
      responseTime: const Duration(seconds: 2),
    );
    final bookmarks = DriftBookmarkRepository(db);
    await bookmarks.add('mine-0001', at: now);
    await bookmarks.add('demo-0001', at: now);

    await repo.removeImported('mine');

    expect((await repo.installedBanks()).map((b) => b.courseId), ['demo']);
    expect(
      (await db.select(db.questions).get()).where(
        (q) => q.id.startsWith('mine-'),
      ),
      isEmpty,
    );
    expect(await bookmarks.watchBookmarkedIds().first, {'demo-0001'});
    expect(await db.select(db.answerEvents).get(), hasLength(1));

    // Re-importing brings the statistics back.
    await repo.import(await repo.previewImport(userBank()));
    final stats = await progress.watchTopicStats().first;
    expect(stats.map((s) => s.courseId), contains('mine'));
  });

  test('built-in banks cannot be removed', () async {
    await expectLater(
      repo.removeImported('demo'),
      throwsA(isA<BankConflictException>()),
    );
  });

  test('removing the last course of a track removes the track', () async {
    final file = (
      name: 'gt.json',
      content: jsonEncode(
        bankJson(
          courseId: 'gt',
          trackId: 'gatech',
          trackTitle: 'Georgia Tech',
          topics: {
            'gt.t': [questionJson('gt-0001')],
          },
        ),
      ),
    );
    await repo.import(await repo.previewImport(file));
    expect(
      (await db.select(db.tracks).get()).map((t) => t.id),
      containsAll(['certifications', 'gatech']),
    );
    await repo.removeImported('gt');
    expect((await db.select(db.tracks).get()).map((t) => t.id), [
      'certifications',
    ]);
  });

  test('a bundled bank takes over an imported course of the same id', () async {
    await repo.import(await repo.previewImport(userBank()));
    final bundledVersion = (
      name: 'mine.json',
      content: jsonEncode(
        bankJson(
          courseId: 'mine',
          courseTitle: 'My Course',
          topics: {
            'mine.t': [questionJson('mine-0001')],
          },
        ),
      ),
    );
    await BankSync(db).syncBundled([bankFile(bankJson()), bundledVersion]);
    final mine = (await repo.installedBanks()).firstWhere(
      (b) => b.courseId == 'mine',
    );
    expect(mine.origin, BankOrigin.bundled);
    expect(mine.questionCount, 1);
  });
}
