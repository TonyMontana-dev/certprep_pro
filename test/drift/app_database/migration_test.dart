// ignore_for_file: unused_local_variable, unused_import
import 'package:certprep_pro/src/data/db/app_database.dart';
import 'package:drift/drift.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'generated/schema.dart';
import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v2.dart' as v2;

/// Migration tests against the schema snapshots in drift_schemas/. When the
/// schema changes, run `dart run drift_dev make-migrations` and add a test.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  group('every upgrade path produces the expected schema', () {
    const versions = GeneratedHelper.versions;
    for (final (i, fromVersion) in versions.indexed) {
      group('from $fromVersion', () {
        for (final toVersion in versions.skip(i + 1)) {
          test('to $toVersion', () async {
            final schema = await verifier.schemaAt(fromVersion);
            final db = AppDatabase(schema.newConnection());
            await verifier.migrateAndValidate(db, toVersion);
            await db.close();
          });
        }
      });
    }
  });

  test('v1 → v2 keeps all data; existing banks count as built in', () async {
    const importedAt = '2026-12-19T10:00:00.000Z';
    await verifier.testWithDataIntegrity(
      oldVersion: 1,
      newVersion: 2,
      createOld: v1.DatabaseAtV1.new,
      createNew: v2.DatabaseAtV2.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch
          ..insert(
            oldDb.tracks,
            const v1.TracksData(id: 'certifications', title: 'Certifications'),
          )
          ..insert(
            oldDb.courses,
            const v1.CoursesData(
              id: 'demo',
              trackId: 'certifications',
              title: 'Demo',
            ),
          )
          ..insert(
            oldDb.topics,
            const v1.TopicsData(
              id: 'demo.t',
              courseId: 'demo',
              title: 'Topic',
              position: 0,
            ),
          )
          ..insert(
            oldDb.questions,
            const v1.QuestionsData(
              id: 'demo-0001',
              topicId: 'demo.t',
              stem: 'Stem?',
              explanation: 'Because.',
              position: 0,
            ),
          )
          ..insert(
            oldDb.bankSources,
            const v1.BankSourcesData(
              courseId: 'demo',
              contentHash: 'abc',
              importedAt: importedAt,
            ),
          )
          ..insert(
            oldDb.bookmarks,
            const v1.BookmarksData(
              questionId: 'demo-0001',
              createdAt: importedAt,
            ),
          );
      },
      validateItems: (newDb) async {
        expect(await newDb.select(newDb.questions).get(), const [
          v2.QuestionsData(
            id: 'demo-0001',
            topicId: 'demo.t',
            stem: 'Stem?',
            explanation: 'Because.',
            isDraft: 0,
            position: 0,
          ),
        ]);
        expect(await newDb.select(newDb.bankSources).get(), const [
          v2.BankSourcesData(
            courseId: 'demo',
            contentHash: 'abc',
            importedAt: importedAt,
            origin: 'bundled',
            sourceName: null,
          ),
        ]);
        expect(await newDb.select(newDb.bookmarks).get(), const [
          v2.BookmarksData(questionId: 'demo-0001', createdAt: importedAt),
        ]);
        expect(await newDb.select(newDb.courses).get(), hasLength(1));
      },
    );
  });
}
