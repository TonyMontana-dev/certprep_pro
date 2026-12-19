import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../data/content/bank_files.dart';
import '../../domain/banks.dart';

/// Largest bank file accepted for import.
const int maxBankFileBytes = 5 * 1024 * 1024;

final installedBanksProvider = FutureProvider.autoDispose<List<InstalledBank>>(
  (ref) => ref.watch(bankRepositoryProvider).installedBanks(),
);

/// Opens the system file picker. Tests override it.
///
/// No type filter is passed: Markdown has no type every phone recognises, so
/// a filter could hide valid .md files. The chosen file is checked instead.
final bankFilePickerProvider = Provider<Future<XFile?> Function()>(
  (ref) => openFile,
);

/// Thrown when a chosen file cannot be read as a bank.
final class BankFileException implements Exception {
  const BankFileException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Reads a picked file as UTF-8 text after checking its type and size.
/// Throws [BankFileException].
Future<BankFile> readBankFile(XFile file) async {
  final name = file.name;
  if (!bankFileExtensions.contains(fileExtension(name))) {
    throw BankFileException(
      '"$name" is not a question bank. Choose a .json or .md file.',
    );
  }
  final size = await file.length();
  if (size > maxBankFileBytes) {
    throw BankFileException(
      '"$name" is ${(size / (1024 * 1024)).toStringAsFixed(1)} MB; '
      'the limit is ${maxBankFileBytes ~/ (1024 * 1024)} MB.',
    );
  }
  try {
    return (name: name, content: utf8.decode(await file.readAsBytes()));
  } on FormatException {
    throw BankFileException('"$name" is not UTF-8 text.');
  }
}
