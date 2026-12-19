import 'dart:io';

import 'package:certprep_pro/src/data/content/bank_files.dart';
import 'package:certprep_pro/src/data/content/bank_sync.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fixtures.dart';

/// Every bank shipped in assets/banks must be valid, so a broken bank fails
/// CI instead of the app.
void main() {
  final files =
      Directory('assets/banks')
          .listSync()
          .whereType<File>()
          .where(
            (f) => bankFileExtensions.contains(
              fileExtension(f.uri.pathSegments.last),
            ),
          )
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  test('bundled banks exist', () {
    expect(files, isNotEmpty);
  });

  for (final file in files) {
    test('${file.path} is a valid bank', () {
      final name = file.uri.pathSegments.last;
      final bank = parseBankFile((
        name: name,
        content: file.readAsStringSync(),
      ));
      expect(bank.questions, isNotEmpty);
      expect(
        name.substring(0, name.lastIndexOf('.')),
        bank.course.id,
        reason: 'name each bank file after its course id',
      );
    });
  }

  test('bundled banks import together', () async {
    final db = memoryDatabase();
    addTearDown(db.close);
    final outcomes = await BankSync(db).syncBundled([
      for (final f in files) (name: f.path, content: f.readAsStringSync()),
    ]);
    expect(outcomes.values, everyElement(BankSyncOutcome.imported));
  });
}
