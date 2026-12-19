import '../../domain/banks.dart';
import 'bank_files.dart';
import 'bank_parser.dart';

/// The result of checking a set of bank files.
final class BankReport {
  const BankReport({required this.lines, required this.valid});

  /// Human-readable lines, one per file or problem.
  final List<String> lines;
  final bool valid;
}

/// Checks [files] one by one, then whether they work together (one file per
/// course, one title per track). Pure Dart, so it runs outside the app.
BankReport checkBankFiles(List<BankFile> files) {
  final lines = <String>[];
  final parsed = <({String name, ParsedBank bank})>[];
  var valid = true;

  for (final file in files) {
    try {
      final bank = parseBankFile(file);
      parsed.add((name: file.name, bank: bank));
      final drafts = bank.questions.where((q) => q.isDraft).length;
      lines.add(
        'OK ${file.name}: ${bank.course.title} (${bank.course.id}), '
        '${_count(bank.topics.length, 'topic')}, '
        '${_count(bank.questions.length, 'question')}'
        '${drafts == 0 ? '' : ', $drafts draft'}',
      );
    } on BankFormatException catch (e) {
      valid = false;
      lines.add('INVALID ${file.name}:');
      lines.addAll(e.issues.map((issue) => '  - $issue'));
    }
  }

  if (parsed.length > 1) {
    try {
      checkBankSet(parsed);
    } on BankConflictException catch (e) {
      valid = false;
      lines.add('CONFLICT: ${e.message}');
    }
  }
  return BankReport(lines: List.unmodifiable(lines), valid: valid);
}

String _count(int n, String noun) => n == 1 ? '1 $noun' : '$n ${noun}s';
