import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';

import '../../domain/banks.dart';
import '../db/app_database.dart';
import 'bank_files.dart';
import 'bank_parser.dart';

/// What a sync did to a bank.
enum BankSyncOutcome { imported, updated, unchanged }

/// SHA-256 of a bank file's text, used to detect changes.
String bankHash(String content) =>
    sha256.convert(utf8.encode(content)).toString();

/// Brings the database in line with bank files.
///
/// A bank is written only when its SHA-256 or origin changed since the last
/// write. Content rows are upserted by their stable ids, so bookmarks and
/// answer history stay attached. Topics, questions and options that a new
/// version removed are deleted. Each bank is applied in one transaction: a
/// failure leaves the previous version intact.
final class BankSync {
  BankSync(this._db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _clock;

  /// Syncs the banks shipped with the app. Validates all [files] first and
  /// throws [BankFormatException] or [BankConflictException] before touching
  /// the database if any is invalid. A bundled bank replaces an imported bank
  /// for the same course.
  Future<Map<String, BankSyncOutcome>> syncBundled(List<BankFile> files) async {
    final parsed = [
      for (final file in files)
        (
          name: file.name,
          bank: parseBankFile(file),
          hash: bankHash(file.content),
        ),
    ];
    checkBankSet([for (final p in parsed) (name: p.name, bank: p.bank)]);

    final outcomes = <String, BankSyncOutcome>{};
    for (final (:name, :bank, :hash) in parsed) {
      outcomes[bank.course.id] = await apply(
        bank,
        hash: hash,
        origin: BankOrigin.bundled,
        sourceName: name,
      );
    }
    return outcomes;
  }

  /// Writes one validated [bank] to the database.
  Future<BankSyncOutcome> apply(
    ParsedBank bank, {
    required String hash,
    required BankOrigin origin,
    required String sourceName,
  }) => _sync(bank, hash, origin, sourceName);

  Future<BankSyncOutcome> _sync(
    ParsedBank bank,
    String hash,
    BankOrigin origin,
    String sourceName,
  ) {
    return _db.transaction(() async {
      final courseId = bank.course.id;
      final existing = await (_db.select(
        _db.bankSources,
      )..where((s) => s.courseId.equals(courseId))).getSingleOrNull();
      if (existing?.contentHash == hash && existing?.origin == origin.name) {
        return BankSyncOutcome.unchanged;
      }

      final questionIds = [for (final q in bank.questions) q.id];
      final topicIds = [for (final t in bank.topics) t.id];

      await _db.batch((b) {
        b.insertAllOnConflictUpdate(_db.tracks, [
          TracksCompanion.insert(id: bank.track.id, title: bank.track.title),
        ]);
        b.insertAllOnConflictUpdate(_db.courses, [
          CoursesCompanion.insert(
            id: courseId,
            trackId: bank.track.id,
            title: bank.course.title,
          ),
        ]);
        b.insertAllOnConflictUpdate(_db.topics, [
          for (final (i, t) in bank.topics.indexed)
            TopicsCompanion.insert(
              id: t.id,
              courseId: courseId,
              title: t.title,
              position: i,
            ),
        ]);
        b.insertAllOnConflictUpdate(_db.questions, [
          for (final (i, q) in bank.questions.indexed)
            QuestionsCompanion.insert(
              id: q.id,
              topicId: q.topicId,
              stem: q.stem,
              explanation: Value(q.explanation),
              isDraft: Value(q.isDraft),
              position: i,
            ),
        ]);
        b.insertAllOnConflictUpdate(_db.questionOptions, [
          for (final q in bank.questions)
            for (final (i, o) in q.options.indexed)
              QuestionOptionsCompanion.insert(
                questionId: q.id,
                optionId: o.id,
                body: o.text,
                isCorrect: o.isCorrect,
                explanation: Value(o.explanation),
                position: i,
              ),
        ]);
      });

      // Remove what this version no longer contains. Upserts above never
      // delete, so cascades only fire for content that is really gone.
      for (final q in bank.questions) {
        await (_db.delete(_db.questionOptions)..where(
              (o) =>
                  o.questionId.equals(q.id) &
                  o.optionId.isNotIn([for (final o in q.options) o.id]),
            ))
            .go();
      }
      final courseTopicIds = _db.selectOnly(_db.topics)
        ..addColumns([_db.topics.id])
        ..where(_db.topics.courseId.equals(courseId));
      await (_db.delete(_db.questions)..where(
            (q) =>
                q.topicId.isInQuery(courseTopicIds) & q.id.isNotIn(questionIds),
          ))
          .go();
      await (_db.delete(
            _db.topics,
          )..where((t) => t.courseId.equals(courseId) & t.id.isNotIn(topicIds)))
          .go();

      await _db
          .into(_db.bankSources)
          .insertOnConflictUpdate(
            BankSourcesCompanion.insert(
              courseId: courseId,
              contentHash: hash,
              importedAt: _clock(),
              origin: Value(origin.name),
              sourceName: Value(sourceName),
            ),
          );
      return existing == null
          ? BankSyncOutcome.imported
          : BankSyncOutcome.updated;
    });
  }
}
