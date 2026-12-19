import 'package:drift/drift.dart';

import '../../domain/banks.dart';
import '../content/bank_files.dart';
import '../content/bank_parser.dart';
import '../content/bank_sync.dart';
import '../db/app_database.dart';

final class DriftBankRepository implements BankRepository {
  DriftBankRepository(this._db, {DateTime Function()? clock})
    : _sync = BankSync(_db, clock: clock);

  final AppDatabase _db;
  final BankSync _sync;

  @override
  Future<List<InstalledBank>> installedBanks() async {
    final rows = await _db
        .customSelect(
          '''
      SELECT b.course_id, c.title AS course_title, t.title AS track_title,
             b.origin, b.source_name, b.imported_at,
             (SELECT COUNT(*) FROM topics tp WHERE tp.course_id = b.course_id)
               AS topic_count,
             (SELECT COUNT(*) FROM questions q
                JOIN topics tp ON tp.id = q.topic_id
               WHERE tp.course_id = b.course_id) AS question_count,
             (SELECT COUNT(*) FROM questions q
                JOIN topics tp ON tp.id = q.topic_id
               WHERE tp.course_id = b.course_id AND q.is_draft = 1)
               AS draft_count
        FROM bank_sources b
        JOIN courses c ON c.id = b.course_id
        JOIN tracks t ON t.id = c.track_id
       ORDER BY c.title
      ''',
          readsFrom: {
            _db.bankSources,
            _db.courses,
            _db.tracks,
            _db.topics,
            _db.questions,
          },
        )
        .get();
    return [
      for (final r in rows)
        InstalledBank(
          courseId: r.read<String>('course_id'),
          courseTitle: r.read<String>('course_title'),
          trackTitle: r.read<String>('track_title'),
          origin:
              BankOrigin.values.asNameMap()[r.read<String>('origin')] ??
              BankOrigin.bundled,
          sourceName: r.readNullable<String>('source_name'),
          importedAt: r.read<DateTime>('imported_at'),
          topicCount: r.read<int>('topic_count'),
          questionCount: r.read<int>('question_count'),
          draftCount: r.read<int>('draft_count'),
        ),
    ];
  }

  @override
  Future<BankImportPreview> previewImport(BankFile file) async {
    final bank = parseBankFile(file);
    final existing = await _checkImportable(bank);
    final hash = bankHash(file.content);
    return BankImportPreview(
      file: file,
      courseId: bank.course.id,
      courseTitle: bank.course.title,
      trackTitle: bank.track.title,
      topicCount: bank.topics.length,
      questionCount: bank.questions.length,
      draftCount: bank.questions.where((q) => q.isDraft).length,
      replacesExisting: existing != null,
      unchanged: existing?.contentHash == hash,
    );
  }

  @override
  Future<void> import(BankImportPreview preview) async {
    // Validate again: the database may have changed since the preview.
    final bank = parseBankFile(preview.file);
    await _checkImportable(bank);
    await _sync.apply(
      bank,
      hash: bankHash(preview.file.content),
      origin: BankOrigin.imported,
      sourceName: preview.file.name,
    );
  }

  @override
  Future<void> removeImported(String courseId) {
    return _db.transaction(() async {
      final source = await (_db.select(
        _db.bankSources,
      )..where((s) => s.courseId.equals(courseId))).getSingleOrNull();
      if (source == null) return;
      if (source.origin != BankOrigin.imported.name) {
        throw const BankConflictException(
          'Built-in question banks cannot be removed.',
        );
      }
      final courseQuestions =
          _db.selectOnly(_db.questions).join([
              innerJoin(
                _db.topics,
                _db.topics.id.equalsExp(_db.questions.topicId),
              ),
            ])
            ..addColumns([_db.questions.id])
            ..where(_db.topics.courseId.equals(courseId));
      await (_db.delete(
        _db.bookmarks,
      )..where((b) => b.questionId.isInQuery(courseQuestions))).go();
      // Cascades to topics, questions, options and the bank source.
      await (_db.delete(_db.courses)..where((c) => c.id.equals(courseId))).go();
      final usedTracks = _db.selectOnly(_db.courses)
        ..addColumns([_db.courses.trackId]);
      await (_db.delete(
        _db.tracks,
      )..where((t) => t.id.isNotInQuery(usedTracks))).go();
    });
  }

  /// Throws [BankConflictException] if [bank] cannot be imported. Returns
  /// the existing imported version, if any.
  Future<BankSourceRow?> _checkImportable(ParsedBank bank) async {
    final existing = await (_db.select(
      _db.bankSources,
    )..where((s) => s.courseId.equals(bank.course.id))).getSingleOrNull();
    if (existing != null && existing.origin != BankOrigin.imported.name) {
      throw BankConflictException(
        'This file is for "${bank.course.title}" (${bank.course.id}), which is '
        'built into the app. Give the course a different id to import it.',
      );
    }
    final track = await (_db.select(
      _db.tracks,
    )..where((t) => t.id.equals(bank.track.id))).getSingleOrNull();
    if (track != null && track.title != bank.track.title) {
      throw BankConflictException(
        'Track "${bank.track.id}" is called "${track.title}" in the app but '
        '"${bank.track.title}" in this file. Use the same title.',
      );
    }
    return existing;
  }
}
