import 'dart:io';

import 'package:certprep_pro/src/data/content/bank_parser.dart';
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
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  test('bundled banks exist', () {
    expect(files, isNotEmpty);
  });

  for (final file in files) {
    test('${file.path} is a valid bank', () {
      final bank = parseBank(file.readAsStringSync(), source: file.path);
      expect(bank.questions, isNotEmpty);
      expect(
        file.uri.pathSegments.last,
        '${bank.course.id}.json',
        reason: 'name each bank file after its course id',
      );
    });
  }

  test('bundled banks import together', () async {
    final db = memoryDatabase();
    addTearDown(db.close);
    final outcomes = await BankSync(db).syncAll([
      for (final f in files) (name: f.path, content: f.readAsStringSync()),
    ]);
    expect(outcomes.values, everyElement(BankSyncOutcome.imported));
  });

  test('migrated content is complete', () {
    // Counts of the legacy bank this content was converted from.
    int count(String course) => parseBank(
      File('assets/banks/$course.json').readAsStringSync(),
      source: course,
    ).questions.length;
    expect(count('isc2-cc'), 67);
    expect(count('comptia-security-plus'), 13);
  });
}
