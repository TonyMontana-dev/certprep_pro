import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

import 'app_database.steps.dart';
import 'tables.dart';

part 'app_database.g.dart';

/// The app's single local database. Nothing in it leaves the device.
@DriftDatabase(
  tables: [
    Tracks,
    Courses,
    Topics,
    Questions,
    QuestionOptions,
    BankSources,
    StudySessions,
    AnswerEvents,
    Bookmarks,
    AppSettings,
  ],
)
final class AppDatabase extends _$AppDatabase {
  /// Opens a database on [executor]; tests pass an in-memory one.
  AppDatabase(super.executor);

  /// Opens the on-device database.
  ///
  /// It lives in the application support directory, which is private to the
  /// app and, unlike Documents, never shown in the iOS Files app.
  factory AppDatabase.onDevice() => AppDatabase(
    driftDatabase(
      name: 'certprep',
      native: const DriftNativeOptions(
        databaseDirectory: getApplicationSupportDirectory,
      ),
    ),
  );

  // Every schema change must bump this and add a migration step. Run
  // `dart run drift_dev make-migrations` after changing the schema.
  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: stepByStep(
      from1To2: (m, schema) async {
        await m.addColumn(schema.questions, schema.questions.isDraft);
        await m.addColumn(schema.bankSources, schema.bankSources.origin);
        await m.addColumn(schema.bankSources, schema.bankSources.sourceName);
      },
    ),
    beforeOpen: (details) async {
      // SQLite leaves foreign keys off unless asked, per connection.
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
