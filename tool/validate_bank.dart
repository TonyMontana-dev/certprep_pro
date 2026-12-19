// Checks question bank files (JSON or Markdown) without running the app.
//
//   dart run tool/validate_bank.dart assets/banks/*.json my-bank.md
//
// Exit code: 0 when every file is valid, 1 when any is not, 64 on bad usage.
import 'dart:convert';
import 'dart:io';

import 'package:certprep_pro/src/data/content/bank_report.dart';
import 'package:certprep_pro/src/domain/banks.dart';

Future<void> main(List<String> paths) async {
  if (paths.isEmpty) {
    stderr.writeln('Usage: dart run tool/validate_bank.dart <bank files...>');
    exitCode = 64;
    return;
  }

  final files = <BankFile>[];
  var readable = true;
  for (final path in paths) {
    try {
      final bytes = await File(path).readAsBytes();
      files.add((name: path, content: utf8.decode(bytes)));
    } on FileSystemException catch (e) {
      stdout.writeln('INVALID $path: cannot read the file (${e.message})');
      readable = false;
    } on FormatException {
      stdout.writeln('INVALID $path: not UTF-8 text');
      readable = false;
    }
  }

  final report = checkBankFiles(files);
  report.lines.forEach(stdout.writeln);
  exitCode = readable && report.valid ? 0 : 1;
}
