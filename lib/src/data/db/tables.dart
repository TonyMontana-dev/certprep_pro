import 'package:drift/drift.dart';

// Content tables hold imported question banks and are keyed by the banks'
// stable string ids, so re-importing a bank updates rows in place and keeps
// bookmarks and history attached.

@DataClassName('TrackRow')
class Tracks extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('CourseRow')
class Courses extends Table {
  TextColumn get id => text()();
  TextColumn get trackId => text().references(Tracks, #id)();
  TextColumn get title => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('TopicRow')
@TableIndex(name: 'topics_course_id', columns: {#courseId})
class Topics extends Table {
  TextColumn get id => text()();
  TextColumn get courseId =>
      text().references(Courses, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text()();

  /// Authored order within the course.
  IntColumn get position => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('QuestionRow')
@TableIndex(name: 'questions_topic_id', columns: {#topicId})
class Questions extends Table {
  TextColumn get id => text()();
  TextColumn get topicId =>
      text().references(Topics, #id, onDelete: KeyAction.cascade)();
  TextColumn get stem => text()();
  TextColumn get explanation => text().nullable()();

  /// Written but not yet reviewed by a person (added in schema 2).
  BoolColumn get isDraft => boolean().withDefault(const Constant(false))();

  /// Authored order within the course.
  IntColumn get position => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('OptionRow')
class QuestionOptions extends Table {
  TextColumn get questionId =>
      text().references(Questions, #id, onDelete: KeyAction.cascade)();

  /// Stable within the question, e.g. `a`.
  TextColumn get optionId => text()();
  TextColumn get body => text()();
  BoolColumn get isCorrect => boolean()();
  TextColumn get explanation => text().nullable()();

  /// Authored order within the question.
  IntColumn get position => integer()();

  @override
  Set<Column<Object>> get primaryKey => {questionId, optionId};
}

/// Which version of each bank is in the database.
@DataClassName('BankSourceRow')
class BankSources extends Table {
  TextColumn get courseId =>
      text().references(Courses, #id, onDelete: KeyAction.cascade)();

  /// SHA-256 of the bank file; the bank is re-imported when it changes.
  TextColumn get contentHash => text()();
  DateTimeColumn get importedAt => dateTime()();

  /// A `BankOrigin` name (added in schema 2; banks before it were bundled).
  TextColumn get origin => text().withDefault(const Constant('bundled'))();

  /// File the bank was read from (added in schema 2).
  TextColumn get sourceName => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {courseId};
}

// User data tables. They reference questions by id without a foreign key, so
// history is never rewritten when bank content changes.

@DataClassName('StudySessionRow')
class StudySessions extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// A `StudyMode` name.
  TextColumn get mode => text()();
  TextColumn get courseId => text()();
  TextColumn get topicId => text().nullable()();
  IntColumn get plannedQuestions => integer()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get finishedAt => dateTime().nullable()();
}

@DataClassName('AnswerEventRow')
@TableIndex(name: 'answer_events_question_id', columns: {#questionId})
@TableIndex(name: 'answer_events_session_id', columns: {#sessionId})
class AnswerEvents extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sessionId =>
      integer().references(StudySessions, #id, onDelete: KeyAction.cascade)();
  TextColumn get questionId => text()();
  TextColumn get selectedOptionId => text()();
  BoolColumn get isCorrect => boolean()();
  DateTimeColumn get answeredAt => dateTime()();
  IntColumn get responseMs => integer()();
}

@DataClassName('BookmarkRow')
class Bookmarks extends Table {
  TextColumn get questionId => text()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {questionId};
}

@DataClassName('SettingRow')
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}
