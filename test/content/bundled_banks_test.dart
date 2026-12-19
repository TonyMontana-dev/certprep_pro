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

  test('the CC bank follows the official 2026 outline', () {
    // ISC2 CC Certification Exam Outline v01/2026, effective 1 September 2026.
    final bank = parseBankFile((
      name: 'isc2-cc.json',
      content: File('assets/banks/isc2-cc.json').readAsStringSync(),
    ));
    expect(bank.topics.map((t) => t.title), [
      'Security Principles',
      'Security Governance',
      'Identity And Access Management (IAM) Concepts',
      'Networking and Cloud Security Concepts',
      'Security Operations and Incident Response',
    ]);
    // The 67 questions from before the restructuring keep their ids.
    final ids = bank.questions.map((q) => q.id).toSet();
    for (var n = 1; n <= 67; n++) {
      expect(ids, contains('isc2-cc-${n.toString().padLeft(4, '0')}'));
    }
  });
}
