/// Question banks: installing, importing and removing them.
library;

/// A bank file's name and text content.
typedef BankFile = ({String name, String content});

/// Where an installed bank came from. Stored by [name]: never rename a value.
enum BankOrigin {
  /// Shipped inside the app; updated with the app, cannot be removed.
  bundled,

  /// Imported by the user from a file; can be updated or removed.
  imported,
}

/// A bank in the database, for the bank list.
final class InstalledBank {
  const InstalledBank({
    required this.courseId,
    required this.courseTitle,
    required this.trackTitle,
    required this.origin,
    required this.sourceName,
    required this.importedAt,
    required this.topicCount,
    required this.questionCount,
    required this.draftCount,
  });

  final String courseId;
  final String courseTitle;
  final String trackTitle;
  final BankOrigin origin;

  /// File name the bank was read from.
  final String? sourceName;
  final DateTime importedAt;
  final int topicCount;
  final int questionCount;

  /// Questions marked as drafts that have not been reviewed yet.
  final int draftCount;
}

/// What importing a file would do, shown to the user before they confirm.
final class BankImportPreview {
  const BankImportPreview({
    required this.file,
    required this.courseId,
    required this.courseTitle,
    required this.trackTitle,
    required this.topicCount,
    required this.questionCount,
    required this.draftCount,
    required this.replacesExisting,
    required this.unchanged,
  });

  final BankFile file;
  final String courseId;
  final String courseTitle;
  final String trackTitle;
  final int topicCount;
  final int questionCount;
  final int draftCount;

  /// An imported bank for this course exists and would be updated.
  final bool replacesExisting;

  /// The same file is already imported; importing changes nothing.
  final bool unchanged;
}

/// Thrown when a bank file is not valid. Lists every problem found, each with
/// where it occurs (a JSON path, or a line number for Markdown).
final class BankFormatException implements Exception {
  BankFormatException(this.source, List<String> issues)
    : issues = List.unmodifiable(issues);

  /// File name or other label of the bank that failed.
  final String source;
  final List<String> issues;

  @override
  String toString() =>
      'Invalid question bank "$source":\n${issues.map((i) => '- $i').join('\n')}';
}

/// Thrown when a valid bank conflicts with other banks, e.g. two files for one
/// course, or an import that would replace a built-in course.
final class BankConflictException implements Exception {
  const BankConflictException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Lists, imports and removes question banks.
abstract interface class BankRepository {
  /// Installed banks, sorted by course title.
  Future<List<InstalledBank>> installedBanks();

  /// Validates [file] and describes what importing it would do. Throws
  /// [BankFormatException] or [BankConflictException]; changes nothing.
  Future<BankImportPreview> previewImport(BankFile file);

  /// Imports the file of [preview], validating it again first.
  Future<void> import(BankImportPreview preview);

  /// Removes an imported bank, its questions and their bookmarks. Answer
  /// history is kept, so re-importing the bank brings its statistics back.
  /// Throws [BankConflictException] for built-in banks.
  Future<void> removeImported(String courseId);
}
