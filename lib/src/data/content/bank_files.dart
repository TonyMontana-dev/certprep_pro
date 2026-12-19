import '../../domain/banks.dart';
import 'bank_parser.dart';
import 'markdown_bank.dart';

/// File extensions accepted as question banks, lower case.
const Set<String> bankFileExtensions = {'json', 'md', 'markdown'};

/// The lower-case extension of [name], or `null` if it has none.
String? fileExtension(String name) {
  final dot = name.lastIndexOf('.');
  if (dot < 0 || dot == name.length - 1) return null;
  return name.substring(dot + 1).toLowerCase();
}

/// Parses [file] as JSON or Markdown, by its extension. Throws
/// [BankFormatException] if the type is not supported or the bank is invalid.
ParsedBank parseBankFile(BankFile file) {
  return switch (fileExtension(file.name)) {
    'json' => parseJsonBank(file.content, source: file.name),
    'md' || 'markdown' => parseMarkdownBank(file.content, source: file.name),
    _ => throw BankFormatException(file.name, [
      'unsupported file type: use a .json or .md file',
    ]),
  };
}
