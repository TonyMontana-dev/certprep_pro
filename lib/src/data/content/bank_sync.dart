import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';

import '../db/app_database.dart';
import 'bank_parser.dart';

/// A bank file's name and raw content.
typedef BankFile = ({String name, String content});

/// What a sync did to each bank, by course id.
enum BankSyncOutcome { imported, updated, unchanged }

/// Thrown when a set of banks cannot be imported together.
final class BankSyncException implements Exception {
  BankSyncException(this.message);

  final String message;

  @override
  String toString() => 'BankSyncException: $message';
}

/// Brings the database in line with a set of bank files.
///
/// Each bank is imported only when its SHA-256 changed since the last import.
/// Content rows are upserted by their stable ids, so bookmarks and answer
/// history stay attached. Topics, questions and options that a new version
/// removed are deleted. Each bank is applied in one transaction: a failure
/// leaves the previous version intact.
final class BankSync {
  BankSync(this._db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _clock;

  /// Validates all [files] first, then imports the changed ones. Throws
  /// [BankFormatException] or [BankSyncException] before touching the database
  /// if any file is invalid.
  Future<Map<String, BankSyncOutcome>> syncAll(List<BankFile> files) async {
    final parsed = <({ParsedBank bank, String hash})>[];
    final courseFiles = <String, String>{};
    final trackTitles = <String, String>{};

    for (final file in files) {
      final bank = parseBank(file.content, source: file.name);
      final previousFile = courseFiles[bank.course.id];
      if (previousFile != null) {
        throw BankSyncException(
          'Course "${bank.course.id}" is defined in both "$previousFile" '
          'and "${file.name}".',
        );
      }
      courseFiles[bank.course.id] = file.name;
      final title = trackTitles.putIfAbsent(
        bank.track.id,
        () => bank.track.title,
      );
      if (title != bank.track.title) {
        throw BankSyncException(
          'Track "${bank.track.id}" has two titles: "$title" and '
          '"${bank.track.title}" (in "${file.name}").',
        );
      }
      parsed.add((
        bank: bank,
        hash: sha256.convert(utf8.encode(file.content)).toString(),
      ));
    }

    final outcomes = <String, BankSyncOutcome>{};
    for (final (:bank, :hash) in parsed) {
      outcomes[bank.course.id] = await _sync(bank, hash);
    }
    return outcomes;
  }

  Future<BankSyncOutcome> _sync(ParsedBank bank, String hash) {
    return _db.transaction(() async {
      final courseId = bank.course.id;
      final existing = await (_db.select(
        _db.bankSources,
      )..where((s) => s.courseId.equals(courseId))).getSingleOrNull();
      if (existing?.contentHash == hash) return BankSyncOutcome.unchanged;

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
            ),
          );
      return existing == null
          ? BankSyncOutcome.imported
          : BankSyncOutcome.updated;
    });
  }
}
